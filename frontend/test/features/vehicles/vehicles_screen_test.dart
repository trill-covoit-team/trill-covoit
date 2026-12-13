import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/features/user/user_api_service.dart';
import 'package:trill_covoit/features/user/user_profile_screen.dart';
import 'package:trill_covoit/features/user/user_provider.dart';
import 'package:trill_covoit/features/vehicles/vehicle_api_service.dart';
import 'package:trill_covoit/features/vehicles/vehicle_provider.dart';
import 'package:trill_covoit/features/vehicles/vehicles_screen.dart';

void main() {
  const baseUrl = 'http://test.local';

  Widget buildApp(
    MockClientHandler handler, {
    String? token = 'jwt-test-token',
    Widget home = const VehiclesScreen(),
  }) {
    final apiClient = ApiClient(
      client: MockClient(handler),
      baseUrl: baseUrl,
      tokenProvider: () => token,
    );

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) =>
              UserProvider(apiService: UserApiService(apiClient: apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => VehicleProvider(
            apiService: VehicleApiService(apiClient: apiClient),
          ),
        ),
      ],
      child: MaterialApp(home: home),
    );
  }

  group('VehiclesScreen — GET /users/me/vehicles', () {
    testWidgets('Affiche un chargement puis la liste des véhicules', (
      tester,
    ) async {
      final completer = Completer<http.Response>();

      await tester.pumpWidget(
        buildApp((request) {
          expect(request.method, 'GET');
          expect(request.url.toString(), '$baseUrl/users/me/vehicles');
          expect(request.headers['Authorization'], 'Bearer jwt-test-token');
          return completer.future;
        }),
      );

      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      completer.complete(
        http.Response(
          jsonEncode([
            {
              'vehicleId': 1,
              'brand': 'Renault',
              'model': 'Clio',
              'passengerCapacity': 4,
            },
            {
              'vehicleId': 2,
              'brand': 'Smart',
              'model': 'Fortwo',
              'passengerCapacity': 1,
            },
          ]),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Renault Clio'), findsOneWidget);
      expect(find.text('4 places passagers'), findsOneWidget);
      expect(find.text('Smart Fortwo'), findsOneWidget);
      expect(find.text('1 place passager'), findsOneWidget);
    });

    testWidgets('Affiche un état vide quand aucun véhicule n\'est enregistré', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildApp((request) async {
          return http.Response(
            jsonEncode([]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      await tester.pumpAndSettle();

      expect(find.text('Aucun véhicule enregistré'), findsOneWidget);
    });

    testWidgets(
      'Affiche une erreur API puis recharge les véhicules en cliquant sur Réessayer',
      (tester) async {
        var calls = 0;

        await tester.pumpWidget(
          buildApp((request) async {
            calls++;
            if (calls == 1) {
              return http.Response(
                jsonEncode({'message': 'Impossible de charger les véhicules.'}),
                503,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode([
                {
                  'vehicleId': 10,
                  'brand': 'Peugeot',
                  'model': '208',
                  'passengerCapacity': 3,
                },
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        await tester.pumpAndSettle();

        expect(
          find.text('Impossible de charger les véhicules.'),
          findsOneWidget,
        );
        expect(find.text('Réessayer'), findsOneWidget);

        await tester.tap(find.text('Réessayer'));
        await tester.pumpAndSettle();

        expect(calls, 2);
        expect(find.text('Peugeot 208'), findsOneWidget);
        expect(find.text('3 places passagers'), findsOneWidget);
        expect(find.text('Impossible de charger les véhicules.'), findsNothing);
      },
    );

    testWidgets(
      'Navigue depuis UserProfileScreen vers VehiclesScreen via la carte Mes véhicules',
      (tester) async {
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
                  'bio': null,
                  'createdAt': '2026-12-03T10:00:00Z',
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.method == 'GET' &&
                request.url.path == '/users/me/vehicles') {
              return http.Response(
                jsonEncode([
                  {
                    'vehicleId': 3,
                    'brand': 'Citroën',
                    'model': 'C3',
                    'passengerCapacity': 4,
                  },
                ]),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response('', 404);
          }, home: const UserProfileScreen()),
        );

        await tester.pumpAndSettle();

        expect(find.text('Mes véhicules'), findsOneWidget);
        await tester.tap(find.text('Mes véhicules'));
        await tester.pumpAndSettle();

        expect(find.text('Citroën C3'), findsOneWidget);
        expect(find.text('4 places passagers'), findsOneWidget);
      },
    );
  });

  group('VehiclesScreen — POST /users/me/vehicles', () {
    testWidgets(
      'Ajoute un véhicule via POST /users/me/vehicles et met à jour la liste',
      (tester) async {
        Map<String, dynamic>? sentPostBody;

        await tester.pumpWidget(
          buildApp((request) async {
            if (request.method == 'GET' &&
                request.url.path == '/users/me/vehicles') {
              return http.Response(
                jsonEncode([]),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.method == 'POST' &&
                request.url.path == '/users/me/vehicles') {
              expect(request.headers['Authorization'], 'Bearer jwt-test-token');
              sentPostBody = jsonDecode(request.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode({
                  'vehicleId': 5,
                  'brand': 'Renault',
                  'model': 'Clio',
                  'passengerCapacity': 4,
                }),
                201,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response('', 404);
          }),
        );

        await tester.pumpAndSettle();

        expect(find.text('Aucun véhicule enregistré'), findsOneWidget);

        await tester.tap(find.byTooltip('Ajouter un véhicule'));
        await tester.pumpAndSettle();

        expect(find.text('Ajouter un véhicule'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Marque'),
          '  Renault  ',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Modèle'),
          ' Clio ',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nombre de places passagers'),
          '4',
        );
        await tester.pump();

        await tester.tap(find.widgetWithText(FilledButton, 'Ajouter'));
        await tester.pumpAndSettle();

        expect(sentPostBody, {
          'brand': 'Renault',
          'model': 'Clio',
          'passengerCapacity': 4,
        });

        expect(find.text('Mes véhicules'), findsOneWidget);
        expect(find.text('Véhicule ajouté.'), findsOneWidget);
        expect(find.text('Renault Clio'), findsOneWidget);
        expect(find.text('4 places passagers'), findsOneWidget);
      },
    );

    testWidgets(
      'Reste sur le formulaire et affiche les erreurs backend en cas d\'échec du POST',
      (tester) async {
        await tester.pumpWidget(
          buildApp((request) async {
            if (request.method == 'GET') {
              return http.Response(
                jsonEncode([]),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({
                'code': 'VALIDATION_ERROR',
                'message': 'Données du véhicule invalides.',
                'fieldErrors': {
                  'brand': 'Marque refusée par le serveur.',
                  'passengerCapacity': 'Capacité invalide.',
                },
              }),
              400,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Ajouter un véhicule'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Marque'),
          'Renault',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Modèle'),
          'Clio',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nombre de places passagers'),
          '4',
        );
        await tester.pump();

        await tester.tap(find.widgetWithText(FilledButton, 'Ajouter'));
        await tester.pumpAndSettle();

        expect(find.text('Ajouter un véhicule'), findsOneWidget);
        expect(find.text('Données du véhicule invalides.'), findsOneWidget);
        expect(find.text('Marque refusée par le serveur.'), findsOneWidget);
        expect(find.text('Capacité invalide.'), findsOneWidget);
      },
    );

    testWidgets(
      'Ne valide les autres champs qu\'à la soumission et bloque le POST si invalide',
      (tester) async {
        var postCalled = false;

        await tester.pumpWidget(
          buildApp((request) async {
            if (request.method == 'GET') {
              return http.Response(
                jsonEncode([]),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.method == 'POST') {
              postCalled = true;
            }
            return http.Response('', 404);
          }),
        );

        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Ajouter un véhicule'));
        await tester.pumpAndSettle();

        // Remplir le premier champ ne doit pas déclencher d'erreur sur les autres.
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Marque'),
          'Renault',
        );
        await tester.pump();

        expect(
          find.text('Le modèle du véhicule est obligatoire.'),
          findsNothing,
        );

        // La soumission déclenche la validation sans envoyer de POST.
        await tester.tap(find.widgetWithText(FilledButton, 'Ajouter'));
        await tester.pump();

        expect(postCalled, isFalse);
        expect(
          find.text('Le modèle du véhicule est obligatoire.'),
          findsOneWidget,
        );
        expect(
          find.text('Le nombre de places du véhicule est obligatoire.'),
          findsOneWidget,
        );
      },
    );
  });

  group('VehiclesScreen — PATCH /users/me/vehicles/{vehicleId}', () {
    testWidgets(
      'Modifie un véhicule via PATCH en n\'envoyant que les champs changés',
      (tester) async {
        Map<String, dynamic>? sentPatchBody;

        await tester.pumpWidget(
          buildApp((request) async {
            if (request.method == 'GET' &&
                request.url.path == '/users/me/vehicles') {
              return http.Response(
                jsonEncode([
                  {
                    'vehicleId': 5,
                    'brand': 'Renault',
                    'model': 'Clio',
                    'passengerCapacity': 4,
                  },
                ]),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.method == 'PATCH' &&
                request.url.path == '/users/me/vehicles/5') {
              expect(request.headers['Authorization'], 'Bearer jwt-test-token');
              sentPatchBody = jsonDecode(request.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode({
                  'vehicleId': 5,
                  'brand': 'Renault',
                  'model': 'Clio V',
                  'passengerCapacity': 3,
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response('', 404);
          }),
        );

        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();

        expect(find.text('Modifier le véhicule'), findsOneWidget);
        final saveButtonBefore = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Enregistrer'),
        );
        expect(saveButtonBefore.onPressed, isNull);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Modèle'),
          'Clio V',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nombre de places passagers'),
          '3',
        );
        await tester.pump();

        await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
        await tester.pumpAndSettle();

        expect(sentPatchBody, {'model': 'Clio V', 'passengerCapacity': 3});

        expect(find.text('Mes véhicules'), findsOneWidget);
        expect(find.text('Véhicule mis à jour.'), findsOneWidget);
        expect(find.text('Renault Clio V'), findsOneWidget);
        expect(find.text('3 places passagers'), findsOneWidget);
      },
    );

    testWidgets(
      'Reste sur le formulaire et affiche le message en cas de conflit 409',
      (tester) async {
        const conflictMessage =
            'La capacité ne peut pas être inférieure aux places proposées sur un trajet publié.';

        await tester.pumpWidget(
          buildApp((request) async {
            if (request.method == 'GET') {
              return http.Response(
                jsonEncode([
                  {
                    'vehicleId': 5,
                    'brand': 'Renault',
                    'model': 'Clio',
                    'passengerCapacity': 4,
                  },
                ]),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({
                'code': 'VEHICLE_CAPACITY_CONFLICT',
                'message': conflictMessage,
              }),
              409,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nombre de places passagers'),
          '2',
        );
        await tester.pump();

        await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
        await tester.pumpAndSettle();

        expect(find.text('Modifier le véhicule'), findsOneWidget);
        expect(find.text(conflictMessage), findsOneWidget);
      },
    );
  });

  group('VehiclesScreen — DELETE /users/me/vehicles/{vehicleId}', () {
    testWidgets(
      'Demande confirmation, annule sans appel API, puis supprime via DELETE (204)',
      (tester) async {
        var deleteCalls = 0;

        await tester.pumpWidget(
          buildApp((request) async {
            if (request.method == 'GET' &&
                request.url.path == '/users/me/vehicles') {
              return http.Response(
                jsonEncode([
                  {
                    'vehicleId': 5,
                    'brand': 'Renault',
                    'model': 'Clio',
                    'passengerCapacity': 4,
                  },
                ]),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.method == 'DELETE' &&
                request.url.path == '/users/me/vehicles/5') {
              deleteCalls++;
              expect(request.headers['Authorization'], 'Bearer jwt-test-token');
              return http.Response('', 204);
            }
            return http.Response('', 404);
          }),
        );

        await tester.pumpAndSettle();

        // Annulation depuis la boîte de dialogue : aucun appel DELETE.
        await tester.tap(find.byIcon(Icons.delete_outline));
        await tester.pumpAndSettle();

        expect(find.text('Supprimer ce véhicule ?'), findsOneWidget);
        expect(
          find.text('Voulez-vous vraiment supprimer Renault Clio ?'),
          findsOneWidget,
        );

        await tester.tap(find.text('Annuler'));
        await tester.pumpAndSettle();

        expect(deleteCalls, 0);
        expect(find.text('Renault Clio'), findsOneWidget);

        // Confirmation : envoi du DELETE et retrait de la liste.
        await tester.tap(find.byIcon(Icons.delete_outline));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Supprimer'));
        await tester.pumpAndSettle();

        expect(deleteCalls, 1);
        expect(find.text('Véhicule supprimé.'), findsOneWidget);
        expect(find.text('Renault Clio'), findsNothing);
        expect(find.text('Aucun véhicule enregistré'), findsOneWidget);
      },
    );

    testWidgets(
      'Conserve le véhicule et affiche le message en cas de conflit 409 (VEHICLE_IN_USE)',
      (tester) async {
        const conflictMessage =
            'Impossible de supprimer un véhicule utilisé par un trajet publié.';

        await tester.pumpWidget(
          buildApp((request) async {
            if (request.method == 'GET') {
              return http.Response(
                jsonEncode([
                  {
                    'vehicleId': 5,
                    'brand': 'Renault',
                    'model': 'Clio',
                    'passengerCapacity': 4,
                  },
                ]),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.method == 'DELETE' &&
                request.url.path == '/users/me/vehicles/5') {
              return http.Response(
                jsonEncode({
                  'code': 'VEHICLE_IN_USE',
                  'message': conflictMessage,
                }),
                409,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response('', 404);
          }),
        );

        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.delete_outline));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Supprimer'));
        await tester.pumpAndSettle();

        expect(find.text(conflictMessage), findsOneWidget);
        expect(find.text('Renault Clio'), findsOneWidget);
      },
    );
  });
}
