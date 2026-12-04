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
}
