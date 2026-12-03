import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/features/user/user_api_service.dart';
import 'package:trill_covoit/features/user/user_profile_screen.dart';
import 'package:trill_covoit/features/user/user_provider.dart';

void main() {
  const baseUrl = 'http://test.local';

  Widget buildApp(
    MockClientHandler handler, {
    String? token = 'jwt-test-token',
    PhotoPickerCallback? pickImage,
  }) {
    final apiClient = ApiClient(
      client: MockClient(handler),
      baseUrl: baseUrl,
      tokenProvider: () => token,
    );
    final userApiService = UserApiService(apiClient: apiClient);

    return ChangeNotifierProvider(
      create: (_) => UserProvider(apiService: userApiService),
      child: MaterialApp(home: UserProfileScreen(pickImage: pickImage)),
    );
  }

  group('UserProfileScreen (intégration)', () {
    testWidgets(
      'Affiche un chargement puis les informations complètes du profil',
      (tester) async {
        final completer = Completer<http.Response>();

        await tester.pumpWidget(
          buildApp((request) {
            expect(request.method, 'GET');
            expect(request.url.toString(), '$baseUrl/users/me');
            expect(request.headers['Authorization'], 'Bearer jwt-test-token');
            return completer.future;
          }),
        );

        // Déclenche le addPostFrameCallback qui lance loadProfile().
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        completer.complete(
          http.Response(
            jsonEncode({
              'userId': 4,
              'email': 'camille@univ-tlse3.fr',
              'firstName': 'Camille',
              'lastName': 'Martin',
              'photoUrl': null,
              'bio': 'Étudiante en informatique, trajets quotidiens.',
              'createdAt': '2026-12-03T10:00:00Z',
            }),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );

        await tester.pumpAndSettle();

        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('Camille Martin'), findsOneWidget);
        expect(find.text('CM'), findsOneWidget);
        expect(find.text('camille@univ-tlse3.fr'), findsOneWidget);
        expect(
          find.text('Étudiante en informatique, trajets quotidiens.'),
          findsOneWidget,
        );
        expect(find.text('Membre depuis décembre 2026'), findsOneWidget);
      },
    );

    testWidgets(
      'Affiche les valeurs de repli quand les champs optionnels sont absents',
      (tester) async {
        await tester.pumpWidget(
          buildApp((request) async {
            return http.Response(
              jsonEncode({
                'userId': 7,
                'email': 'etudiant@univ-tlse3.fr',
                'firstName': null,
                'lastName': null,
                'photoUrl': null,
                'bio': null,
                'createdAt': '2026-01-15T08:30:00Z',
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        await tester.pumpAndSettle();

        expect(find.text('E'), findsOneWidget);
        expect(find.text('etudiant@univ-tlse3.fr'), findsOneWidget);
        expect(find.text('Aucune bio renseignée.'), findsOneWidget);
        expect(find.text('Membre depuis janvier 2026'), findsOneWidget);
      },
    );

    testWidgets(
      'Affiche une erreur API puis recharge le profil en cliquant sur Réessayer',
      (tester) async {
        var calls = 0;

        await tester.pumpWidget(
          buildApp((request) async {
            calls++;
            if (calls == 1) {
              return http.Response(
                jsonEncode({'message': 'Service temporairement indisponible.'}),
                503,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({
                'userId': 4,
                'email': 'camille@univ-tlse3.fr',
                'firstName': 'Camille',
                'lastName': 'Martin',
                'photoUrl': null,
                'bio': null,
                'createdAt': '2026-12-03T10:00:00Z',
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        await tester.pumpAndSettle();

        expect(
          find.text('Service temporairement indisponible.'),
          findsOneWidget,
        );
        expect(find.text('Réessayer'), findsOneWidget);

        await tester.tap(find.text('Réessayer'));
        await tester.pumpAndSettle();

        expect(calls, 2);
        expect(find.text('Camille Martin'), findsOneWidget);
        expect(find.text('Service temporairement indisponible.'), findsNothing);
      },
    );

    testWidgets(
      'Modifie le profil via PATCH /users/me en n\'envoyant que les champs changés',
      (tester) async {
        Map<String, dynamic>? sentPatchBody;

        await tester.pumpWidget(
          buildApp((request) async {
            if (request.method == 'GET' && request.url.path == '/users/me') {
              return http.Response(
                jsonEncode({
                  'userId': 4,
                  'email': 'camille@univ-tlse3.fr',
                  'firstName': 'Camille',
                  'lastName': 'Martin',
                  'photoUrl': null,
                  'bio': 'Ancienne bio',
                  'createdAt': '2026-12-03T10:00:00Z',
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.method == 'PATCH' && request.url.path == '/users/me') {
              expect(request.headers['Authorization'], 'Bearer jwt-test-token');
              sentPatchBody = jsonDecode(request.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode({
                  'userId': 4,
                  'email': 'camille@univ-tlse3.fr',
                  'firstName': 'Léo',
                  'lastName': 'Martin',
                  'photoUrl': null,
                  'bio': null,
                  'createdAt': '2026-12-03T10:00:00Z',
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response('', 404);
          }),
        );

        await tester.pumpAndSettle();

        // Ouvre l'écran d'édition depuis UserProfileScreen.
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();

        expect(find.text('Modifier mon profil'), findsOneWidget);
        final saveButtonBefore = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Enregistrer'),
        );
        expect(saveButtonBefore.onPressed, isNull);

        // Modifie le prénom et efface la bio, sans toucher au nom.
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Prénom'),
          'Léo',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'À propos'),
          '',
        );
        await tester.pump();

        await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
        await tester.pumpAndSettle();

        // Vérifie que seul ce qui a changé a été envoyé (jamais de null, bio effacée via "").
        expect(sentPatchBody, {'firstName': 'Léo', 'bio': ''});

        // Retour sur UserProfileScreen avec les nouvelles données.
        expect(find.text('Mon profil'), findsOneWidget);
        expect(find.text('Léo Martin'), findsOneWidget);
        expect(find.text('Aucune bio renseignée.'), findsOneWidget);
      },
    );

    testWidgets(
      'Reste sur le formulaire et affiche les erreurs backend en cas d\'échec du PATCH',
      (tester) async {
        await tester.pumpWidget(
          buildApp((request) async {
            if (request.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'userId': 4,
                  'email': 'camille@univ-tlse3.fr',
                  'firstName': 'Camille',
                  'lastName': 'Martin',
                  'photoUrl': null,
                  'bio': null,
                  'createdAt': '2026-12-03T10:00:00Z',
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({
                'code': 'VALIDATION_ERROR',
                'message': 'Données invalides.',
                'fieldErrors': {'firstName': 'Prénom refusé par le serveur.'},
              }),
              400,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Prénom'),
          'Léo',
        );
        await tester.pump();

        await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
        await tester.pumpAndSettle();

        expect(find.text('Modifier mon profil'), findsOneWidget);
        expect(find.text('Données invalides.'), findsOneWidget);
        expect(find.text('Prénom refusé par le serveur.'), findsOneWidget);
      },
    );

    testWidgets(
      'Envoie la photo via PUT /users/me/photo en multipart et met à jour le profil',
      (tester) async {
        var putCalled = false;
        ImageSource? pickedSource;

        await tester.pumpWidget(
          buildApp(
            (request) async {
              if (request.method == 'GET' && request.url.path == '/users/me') {
                return http.Response(
                  jsonEncode({
                    'userId': 4,
                    'email': 'camille@univ-tlse3.fr',
                    'firstName': 'Camille',
                    'lastName': 'Martin',
                    'photoUrl': null,
                    'bio': null,
                    'createdAt': '2026-12-03T10:00:00Z',
                  }),
                  200,
                  headers: {'content-type': 'application/json'},
                );
              }
              if (request.method == 'PUT' &&
                  request.url.path == '/users/me/photo') {
                putCalled = true;
                expect(
                  request.headers['Authorization'],
                  'Bearer jwt-test-token',
                );
                expect(
                  request.headers['content-type'],
                  contains('multipart/form-data'),
                );
                expect(request.body, contains('name="file"'));
                expect(request.body, contains('filename="avatar.jpg"'));

                return http.Response(
                  jsonEncode({
                    'userId': 4,
                    'email': 'camille@univ-tlse3.fr',
                    'firstName': 'Camille',
                    'lastName': 'Martin',
                    'photoUrl': 'http://test.local/photos/user_4_new.jpg',
                    'bio': null,
                    'createdAt': '2026-12-03T10:00:00Z',
                  }),
                  200,
                  headers: {'content-type': 'application/json'},
                );
              }
              return http.Response('', 404);
            },
            pickImage: (source) async {
              pickedSource = source;
              return (bytes: [1, 2, 3], filename: 'avatar.jpg');
            },
          ),
        );

        await tester.pumpAndSettle();

        // Ouvre le menu photo : pas de photo -> "Supprimer la photo" masqué.
        await tester.tap(find.byTooltip('Modifier la photo de profil'));
        await tester.pumpAndSettle();

        expect(find.text('Choisir depuis la galerie'), findsOneWidget);
        expect(find.text('Supprimer la photo'), findsNothing);

        await tester.tap(find.text('Choisir depuis la galerie'));
        await tester.pumpAndSettle();

        expect(pickedSource, ImageSource.gallery);
        expect(putCalled, isTrue);
        expect(find.text('Photo de profil mise à jour.'), findsOneWidget);

        // Si on rouvre le menu, l'option de suppression est maintenant présente.
        await tester.tap(find.byTooltip('Modifier la photo de profil'));
        await tester.pumpAndSettle();
        expect(find.text('Supprimer la photo'), findsOneWidget);
      },
    );

    testWidgets(
      'Supprime la photo via DELETE /users/me/photo (204) et revient aux initiales',
      (tester) async {
        var deleteCalled = false;

        await tester.pumpWidget(
          buildApp((request) async {
            if (request.method == 'GET' && request.url.path == '/users/me') {
              return http.Response(
                jsonEncode({
                  'userId': 4,
                  'email': 'camille@univ-tlse3.fr',
                  'firstName': 'Camille',
                  'lastName': 'Martin',
                  'photoUrl': 'http://test.local/photos/user_4.jpg',
                  'bio': null,
                  'createdAt': '2026-12-03T10:00:00Z',
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.method == 'DELETE' &&
                request.url.path == '/users/me/photo') {
              deleteCalled = true;
              expect(request.headers['Authorization'], 'Bearer jwt-test-token');
              return http.Response('', 204);
            }
            return http.Response('', 404);
          }),
        );

        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Modifier la photo de profil'));
        await tester.pumpAndSettle();

        expect(find.text('Supprimer la photo'), findsOneWidget);

        await tester.tap(find.text('Supprimer la photo'));
        await tester.pumpAndSettle();

        expect(deleteCalled, isTrue);
        expect(find.text('Photo de profil supprimée.'), findsOneWidget);
        expect(find.text('CM'), findsOneWidget);

        // L'option de suppression a bien disparu du menu.
        await tester.tap(find.byTooltip('Modifier la photo de profil'));
        await tester.pumpAndSettle();
        expect(find.text('Supprimer la photo'), findsNothing);
      },
    );
  });
}
