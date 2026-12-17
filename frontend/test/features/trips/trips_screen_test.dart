import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/features/trips/my_trips_screen.dart';
import 'package:trill_covoit/features/trips/trip_api_service.dart';
import 'package:trill_covoit/features/trips/trip_detail_screen.dart';
import 'package:trill_covoit/features/trips/trip_provider.dart';

void main() {
  const baseUrl = 'http://test.local';
  const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
  const pricingRule =
      '0,20 €/km (hors péages), réparti entre le conducteur et les places proposées (minimum 0,50 €).';

  Map<String, dynamic> tripJson({
    int tripId = 3,
    String departureAddress = '118 Route de Narbonne, 31062 Toulouse',
    String arrivalAddress = 'Place Sainte-Cécile, 81000 Albi',
    String departureDatetime = '2026-12-21T16:30:00Z',
    int offeredSeats = 3,
    int availableSeats = 3,
    double distanceKm = 84.65,
    int durationMinutes = 69,
    double estimatedTotalCost = 16.93,
    double pricePerSeat = 4.23,
    String status = 'PUBLISHED',
    String? bio = 'Étudiant à l\'IUT de Toulouse, trajets quotidiens.',
    String vehicleBrand = 'Renault',
    String vehicleModel = 'Clio V',
    int vehicleCapacity = 4,
  }) => {
    'tripId': tripId,
    'departureAddress': departureAddress,
    'departureLat': 43.5618,
    'departureLng': 1.4697,
    'arrivalAddress': arrivalAddress,
    'arrivalLat': 43.9285,
    'arrivalLng': 2.1426,
    'departureDatetime': departureDatetime,
    'offeredSeats': offeredSeats,
    'availableSeats': availableSeats,
    'distanceKm': distanceKm,
    'durationMinutes': durationMinutes,
    'estimatedTotalCost': estimatedTotalCost,
    'pricePerSeat': pricePerSeat,
    'pricingRule': pricingRule,
    'status': status,
    'driver': {
      'userId': 1,
      'firstName': 'Camille',
      'lastName': 'Martin',
      'photoUrl': null,
      'bio': bio,
      'createdAt': '2026-01-15T10:00:00Z',
    },
    'vehicle': {
      'vehicleId': 1,
      'brand': vehicleBrand,
      'model': vehicleModel,
      'passengerCapacity': vehicleCapacity,
    },
  };

  Widget buildApp(
    MockClientHandler handler, {
    String? token = 'jwt-test-token',
    Widget home = const MyTripsScreen(),
  }) {
    final apiClient = ApiClient(
      client: MockClient(handler),
      baseUrl: baseUrl,
      tokenProvider: () => token,
    );

    return ChangeNotifierProvider(
      create: (_) =>
          TripProvider(apiService: TripApiService(apiClient: apiClient)),
      child: MaterialApp(home: home),
    );
  }

  group('MyTripsScreen — GET /users/me/trips', () {
    testWidgets(
      'Affiche un chargement puis la liste des trajets avec leurs statuts et places',
      (tester) async {
        final completer = Completer<http.Response>();

        await tester.pumpWidget(
          buildApp((request) {
            expect(request.method, 'GET');
            expect(request.url.toString(), '$baseUrl/users/me/trips');
            expect(request.headers['Authorization'], 'Bearer jwt-test-token');
            return completer.future;
          }),
        );

        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        completer.complete(
          http.Response(
            jsonEncode([
              tripJson(
                tripId: 3,
                status: 'PUBLISHED',
                offeredSeats: 3,
                availableSeats: 3,
                pricePerSeat: 4.23,
              ),
              tripJson(
                tripId: 4,
                departureAddress: 'Place de la Mairie, 31170 Tournefeuille',
                arrivalAddress: '133B Avenue de Rangueil, 31400 Toulouse',
                status: 'CANCELLED',
                offeredSeats: 3,
                availableSeats: 1,
                pricePerSeat: 0.80,
              ),
              tripJson(
                tripId: 5,
                departureAddress: 'Gare SNCF de Colomiers',
                arrivalAddress: 'Département Informatique Rangueil',
                status: 'COMPLETED',
                offeredSeats: 2,
                availableSeats: 0,
                pricePerSeat: 1.01,
              ),
            ]),
            200,
            headers: jsonHeaders,
          ),
        );

        await tester.pumpAndSettle();

        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('Publié'), findsOneWidget);
        expect(find.text('Annulé'), findsOneWidget);
        expect(find.text('Terminé'), findsOneWidget);
        expect(find.text('Place Sainte-Cécile, 81000 Albi'), findsOneWidget);
        expect(find.text('3 places libres / 3'), findsOneWidget);
        expect(find.text('1 place libre / 3'), findsOneWidget);
        expect(find.text('Complet (0/2)'), findsOneWidget);
        expect(find.text('4,23 € / place'), findsOneWidget);
        expect(find.text('0,80 € / place'), findsOneWidget);
      },
    );

    testWidgets('Affiche un état vide quand aucun trajet n\'est publié', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildApp((request) async {
          return http.Response(jsonEncode([]), 200, headers: jsonHeaders);
        }),
      );

      await tester.pumpAndSettle();

      expect(find.text('Aucun trajet publié'), findsOneWidget);
    });

    testWidgets(
      'Affiche une erreur API puis recharge les trajets en cliquant sur Réessayer',
      (tester) async {
        var calls = 0;

        await tester.pumpWidget(
          buildApp((request) async {
            calls++;
            if (calls == 1) {
              return http.Response(
                jsonEncode({'message': 'Impossible de charger vos trajets.'}),
                503,
                headers: jsonHeaders,
              );
            }
            return http.Response(
              jsonEncode([tripJson()]),
              200,
              headers: jsonHeaders,
            );
          }),
        );

        await tester.pumpAndSettle();

        expect(find.text('Impossible de charger vos trajets.'), findsOneWidget);
        expect(find.text('Réessayer'), findsOneWidget);

        await tester.tap(find.text('Réessayer'));
        await tester.pumpAndSettle();

        expect(calls, 2);
        expect(find.text('Place Sainte-Cécile, 81000 Albi'), findsOneWidget);
        expect(find.text('Impossible de charger vos trajets.'), findsNothing);
      },
    );
  });

  group('TripDetailScreen — GET /trips/{tripId}', () {
    testWidgets(
      'Navigue depuis MyTripsScreen vers TripDetailScreen et affiche le détail complet',
      (tester) async {
        var detailCalls = 0;

        await tester.pumpWidget(
          buildApp((request) async {
            if (request.method == 'GET' &&
                request.url.path == '/users/me/trips') {
              return http.Response(
                jsonEncode([tripJson(tripId: 3)]),
                200,
                headers: jsonHeaders,
              );
            }
            if (request.method == 'GET' && request.url.path == '/trips/3') {
              detailCalls++;
              expect(request.headers['Authorization'], 'Bearer jwt-test-token');
              return http.Response(
                jsonEncode(tripJson(tripId: 3)),
                200,
                headers: jsonHeaders,
              );
            }
            return http.Response('', 404);
          }),
        );

        await tester.pumpAndSettle();

        await tester.tap(find.text('Place Sainte-Cécile, 81000 Albi'));
        await tester.pumpAndSettle();

        expect(detailCalls, 1);
        expect(find.byType(TripDetailScreen), findsOneWidget);
        expect(find.text('Détail du trajet'), findsOneWidget);
        expect(find.text('Publié'), findsOneWidget);
        expect(
          find.text('118 Route de Narbonne, 31062 Toulouse'),
          findsOneWidget,
        );
        expect(find.text('Place Sainte-Cécile, 81000 Albi'), findsOneWidget);
        expect(find.text('84,7 km'), findsOneWidget);
        expect(find.text('1 h 09'), findsOneWidget);
        expect(find.text('3 places libres sur 3 proposées'), findsOneWidget);
        expect(find.text('4,23 €'), findsOneWidget);
        expect(find.text('16,93 €'), findsOneWidget);
        expect(find.text(pricingRule), findsOneWidget);
        expect(find.text('Camille Martin'), findsOneWidget);
        expect(find.text('CM'), findsOneWidget);
        expect(find.text('Membre depuis janvier 2026'), findsOneWidget);
        expect(
          find.text('Étudiant à l\'IUT de Toulouse, trajets quotidiens.'),
          findsOneWidget,
        );
        expect(find.text('Renault Clio V'), findsOneWidget);
        expect(find.text('4 places passagers'), findsNothing);
      },
    );

    testWidgets(
      'Affiche une erreur sur le détail puis recharge au clic sur Réessayer',
      (tester) async {
        var calls = 0;

        await tester.pumpWidget(
          buildApp((request) async {
            expect(request.method, 'GET');
            expect(request.url.path, '/trips/42');
            calls++;
            if (calls == 1) {
              return http.Response(
                jsonEncode({'message': 'Trajet introuvable.'}),
                404,
                headers: jsonHeaders,
              );
            }
            return http.Response(
              jsonEncode(
                tripJson(
                  tripId: 42,
                  durationMinutes: 28,
                  distanceKm: 15.88,
                  availableSeats: 0,
                  offeredSeats: 2,
                ),
              ),
              200,
              headers: jsonHeaders,
            );
          }, home: const TripDetailScreen(tripId: 42)),
        );

        await tester.pumpAndSettle();

        expect(find.text('Trajet introuvable.'), findsOneWidget);
        await tester.tap(find.text('Réessayer'));
        await tester.pumpAndSettle();

        expect(calls, 2);
        expect(find.text('15,9 km'), findsOneWidget);
        expect(find.text('28 min'), findsOneWidget);
        expect(find.text('Complet (0 sur 2 proposées)'), findsOneWidget);
      },
    );
  });
}
