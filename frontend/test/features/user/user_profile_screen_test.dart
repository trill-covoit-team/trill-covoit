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

void main() {
  const baseUrl = 'http://test.local';

  Widget buildApp(
    MockClientHandler handler, {
    String? token = 'jwt-test-token',
  }) {
    final apiClient = ApiClient(
      client: MockClient(handler),
      baseUrl: baseUrl,
      tokenProvider: () => token,
    );
    final userApiService = UserApiService(apiClient: apiClient);

    return ChangeNotifierProvider(
      create: (_) => UserProvider(apiService: userApiService),
      child: const MaterialApp(home: UserProfileScreen()),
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
        expect(find.text('camille@univ-tlse3.fr'), findsNWidgets(2));
        expect(
          find.text('Étudiante en informatique, trajets quotidiens.'),
          findsOneWidget,
        );
        expect(find.text('décembre 2026'), findsOneWidget);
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
        expect(find.text('etudiant@univ-tlse3.fr'), findsNWidgets(2));
        expect(find.text('Aucune bio renseignée.'), findsOneWidget);
        expect(find.text('janvier 2026'), findsOneWidget);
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
  });
}
