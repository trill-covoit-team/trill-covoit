import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/location/geocoding_service.dart';
import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/core/theme/app_theme.dart';
import 'package:trill_covoit/features/trips/create_trip_screen.dart';
import 'package:trill_covoit/features/trips/trip_api_service.dart';
import 'package:trill_covoit/features/trips/trip_detail_screen.dart';
import 'package:trill_covoit/features/trips/trip_provider.dart';
import 'package:trill_covoit/features/vehicles/vehicle_api_service.dart';
import 'package:trill_covoit/features/vehicles/vehicle_form_screen.dart';
import 'package:trill_covoit/features/vehicles/vehicle_provider.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const baseUrl = 'http://test.local';
  const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
  final fixedNow = DateTime(2027, 1, 10, 9, 0);

  http.Response jsonResponse(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status, headers: jsonHeaders);

  Map<String, dynamic> vehicleJson({
    int id = 1,
    String brand = 'Peugeot',
    String model = '208',
    int capacity = 4,
  }) => {
    'vehicleId': id,
    'brand': brand,
    'model': model,
    'passengerCapacity': capacity,
    'status': 'ACTIVE',
  };

  Map<String, dynamic> tripJson({
    int id = 42,
    String departure = 'Place de la Mairie 31170 Tournefeuille',
    String arrival = 'I.U.T. Rangueil, 31000 Toulouse',
    String datetime = '2027-01-15T09:00:00.000Z',
    int seats = 2,
  }) => {
    'tripId': id,
    'departureAddress': departure,
    'departureLat': 43.5832,
    'departureLng': 1.3457,
    'arrivalAddress': arrival,
    'arrivalLat': 43.570548,
    'arrivalLng': 1.464745,
    'departureDatetime': datetime,
    'offeredSeats': seats,
    'availableSeats': seats,
    'distanceKm': 12.15,
    'durationMinutes': 16,
    'estimatedTotalCost': 2.43,
    'pricePerSeat': 0.81,
    'pricingRule': '0,20 €/km (hors péages), réparti entre le conducteur et les places proposées.',
    'status': 'PUBLISHED',
    'driver': {
      'userId': 7,
      'firstName': 'Camille',
      'lastName': 'Martin',
      'photoUrl': null,
      'bio': null,
      'createdAt': '2026-10-15T10:00:00Z',
    },
    'vehicle': vehicleJson(),
  };

  http.Response ignHandler(http.Request request) {
    final q = (request.url.queryParameters['q'] ?? '').toLowerCase();
    final features = <Map<String, dynamic>>[
      if (q.contains('tournefeuille'))
        {
          'type': 'Feature',
          // GeoJSON : [longitude, latitude]
          'geometry': {
            'type': 'Point',
            'coordinates': [1.3457, 43.5832],
          },
          'properties': {
            'label': 'Place de la Mairie 31170 Tournefeuille',
            'context': '31, Haute-Garonne, Occitanie',
            'score': 0.95,
            '_type': 'address',
          },
        },
      if (q.contains('rangueil'))
        {
          'type': 'Feature',
          // GeoJSON : [longitude, latitude]
          'geometry': {
            'type': 'Point',
            'coordinates': [1.464745, 43.570548],
          },
          'properties': {
            'toponym': 'I.U.T. Rangueil',
            'postcode': ['31000'],
            'city': ['Toulouse'],
            'category': ['enseignement supérieur'],
            'score': 0.88,
            '_type': 'poi',
          },
        },
    ];
    return jsonResponse({'type': 'FeatureCollection', 'features': features});
  }

  ({Widget app, TripProvider tripProvider}) buildApp(MockClientHandler handler) {
    final mockClient = MockClient(handler);
    final apiClient = ApiClient(
      client: mockClient,
      baseUrl: baseUrl,
      tokenProvider: () => 'jwt-test-token',
    );
    final tripProvider = TripProvider(apiService: TripApiService(apiClient: apiClient));

    final app = MultiProvider(
      providers: [
        Provider<GeocodingService>.value(value: GeocodingService(client: mockClient)),
        ChangeNotifierProvider(
          create: (_) => VehicleProvider(apiService: VehicleApiService(apiClient: apiClient)),
        ),
        ChangeNotifierProvider<TripProvider>.value(value: tripProvider),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: CreateTripScreen(nowProvider: () => fixedNow),
      ),
    );
    return (app: app, tripProvider: tripProvider);
  }

  Future<void> tapPublish(WidgetTester tester) async {
    final button = find.widgetWithText(FilledButton, 'Publier le trajet');
    await tester.scrollUntilVisible(button, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Future<void> fillRouteAndSchedule(WidgetTester tester) async {
    final fields = find.byType(TextFormField);

    await tester.enterText(fields.at(0), 'Tournefeuille');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Place de la Mairie 31170 Tournefeuille'));
    await tester.pumpAndSettle();

    await tester.enterText(fields.at(1), 'IUT Rangueil');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I.U.T. Rangueil, 31000 Toulouse'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Choisir une date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Choisir une heure'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Cas 0 véhicule : ouvre VehicleFormScreen et sélectionne automatiquement le véhicule créé',
    (tester) async {
      final harness = buildApp((request) async {
        if (request.url.host == 'data.geopf.fr') return ignHandler(request);
        if (request.method == 'GET' && request.url.path == '/users/me/vehicles') {
          return jsonResponse([]);
        }
        if (request.method == 'POST' && request.url.path == '/users/me/vehicles') {
          return jsonResponse(vehicleJson(id: 9, brand: 'Renault', model: 'Clio', capacity: 3), 201);
        }
        return jsonResponse({'message': 'Non trouvé'}, 404);
      });

      await tester.pumpWidget(harness.app);
      await tester.pumpAndSettle();

      expect(find.text('Aucun véhicule enregistré'), findsOneWidget);
      await tester.tap(find.text('Ajouter un véhicule'));
      await tester.pumpAndSettle();
      expect(find.byType(VehicleFormScreen), findsOneWidget);

      final vehicleFields = find.byType(TextFormField);
      await tester.enterText(vehicleFields.at(0), 'Renault');
      await tester.enterText(vehicleFields.at(1), 'Clio');
      await tester.enterText(vehicleFields.at(2), '3');
      await tester.tap(find.text('Ajouter'));
      await tester.pumpAndSettle();

      expect(find.byType(CreateTripScreen), findsOneWidget);
      expect(find.text('Renault Clio (3 places)'), findsOneWidget);
      expect(find.text('Max. 3 places'), findsOneWidget);
    },
  );

  testWidgets(
    'Publie un trajet (IGN [lng, lat] -> (lat, lng), UTC Z), trie myTrips DESC, reset et ouvre TripDetailScreen',
    (tester) async {
      Map<String, dynamic>? sentBody;
      final expectedUtcIso = DateTime(2027, 1, 15, 10, 0).toUtc().toIso8601String();

      final harness = buildApp((request) async {
        if (request.url.host == 'data.geopf.fr') {
          expect(request.headers.containsKey('Authorization'), isFalse);
          return ignHandler(request);
        }
        if (request.method == 'GET' && request.url.path == '/users/me/vehicles') {
          return jsonResponse([vehicleJson()]);
        }
        if (request.method == 'GET' && request.url.path == '/users/me/trips') {
          return jsonResponse([
            tripJson(id: 10, departure: 'Ancien trajet', datetime: '2027-01-12T08:00:00Z'),
            tripJson(id: 11, departure: 'Trajet plus tardif', datetime: '2027-01-20T08:00:00Z'),
          ]);
        }
        if (request.method == 'POST' && request.url.path == '/trips') {
          expect(request.headers['Authorization'], 'Bearer jwt-test-token');
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse(tripJson(id: 42, datetime: expectedUtcIso, seats: 2), 201);
        }
        if (request.method == 'GET' && request.url.path == '/trips/42') {
          return jsonResponse(tripJson(id: 42, datetime: expectedUtcIso, seats: 2));
        }
        return jsonResponse({'message': 'Non trouvé'}, 404);
      });

      await harness.tripProvider.loadMyTrips();
      await tester.pumpWidget(harness.app);
      await tester.pumpAndSettle();

      await fillRouteAndSchedule(tester);

      final incrementButton = find.byTooltip('Augmenter le nombre de places');
      await tester.ensureVisible(incrementButton);
      await tester.pumpAndSettle();
      await tester.tap(incrementButton);
      await tester.pump();
      expect(find.text('2'), findsOneWidget);

      await tapPublish(tester);

      expect(sentBody, {
        'vehicleId': 1,
        'departureAddress': 'Place de la Mairie 31170 Tournefeuille',
        'departureLat': 43.5832,
        'departureLng': 1.3457,
        'arrivalAddress': 'I.U.T. Rangueil, 31000 Toulouse',
        'arrivalLat': 43.570548,
        'arrivalLng': 1.464745,
        'departureDatetime': expectedUtcIso,
        'offeredSeats': 2,
      });
      expect(expectedUtcIso.endsWith('Z'), isTrue);
      expect(harness.tripProvider.myTrips.map((t) => t.tripId).toList(), [11, 42, 10]);

      expect(find.byType(TripDetailScreen), findsOneWidget);
      expect(find.text('Place de la Mairie 31170 Tournefeuille'), findsOneWidget);
      expect(find.text('I.U.T. Rangueil, 31000 Toulouse'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      expect(tester.widget<TextFormField>(fields.at(0)).controller!.text, isEmpty);
      expect(tester.widget<TextFormField>(fields.at(1)).controller!.text, isEmpty);
      expect(find.text('Choisir une date'), findsOneWidget);
      expect(find.text('Choisir une heure'), findsOneWidget);
    },
  );

  testWidgets('Validation client et erreurs API 400 (fieldErrors), 404 et 409', (tester) async {
    var postAttempts = 0;
    late http.Response nextPostResponse;

    final harness = buildApp((request) async {
      if (request.url.host == 'data.geopf.fr') return ignHandler(request);
      if (request.method == 'GET' && request.url.path == '/users/me/vehicles') {
        return jsonResponse([vehicleJson()]);
      }
      if (request.method == 'POST' && request.url.path == '/trips') {
        postAttempts++;
        return nextPostResponse;
      }
      return jsonResponse({'message': 'Non trouvé'}, 404);
    });

    await tester.pumpWidget(harness.app);
    await tester.pumpAndSettle();

    // Soumission à vide : bloquée côté client + scroll auto en haut.
    await tapPublish(tester);
    expect(postAttempts, 0);
    expect(find.text("L'adresse de départ est obligatoire."), findsOneWidget);
    expect(find.text("L'adresse d'arrivée est obligatoire."), findsOneWidget);
    expect(find.text("La date et l'heure de départ sont obligatoires."), findsOneWidget);

    await fillRouteAndSchedule(tester);

    // 400 VALIDATION_ERROR + fieldErrors
    nextPostResponse = jsonResponse({
      'code': 'VALIDATION_ERROR',
      'message': 'Certaines informations sont invalides.',
      'fieldErrors': {
        'departureDatetime': "La date et l'heure de départ doivent être dans le futur.",
      },
    }, 400);
    await tapPublish(tester);
    expect(postAttempts, 1);
    expect(find.byType(CreateTripScreen), findsOneWidget);
    expect(find.text('Certaines informations sont invalides.'), findsOneWidget);
    expect(
      find.text("La date et l'heure de départ doivent être dans le futur."),
      findsOneWidget,
    );

    // 404 VEHICLE_NOT_FOUND (affiché une seule fois dans la bannière)
    nextPostResponse = jsonResponse({
      'code': 'VEHICLE_NOT_FOUND',
      'message': 'Le véhicule sélectionné est introuvable.',
    }, 404);
    await tapPublish(tester);
    expect(postAttempts, 2);
    expect(find.text('Le véhicule sélectionné est introuvable.'), findsOneWidget);

    // 409 TRIP_CAPACITY_EXCEEDED (affiché une seule fois dans la bannière)
    nextPostResponse = jsonResponse({
      'code': 'TRIP_CAPACITY_EXCEEDED',
      'message': 'Le nombre de places dépasse la capacité du véhicule.',
    }, 409);
    await tapPublish(tester);
    expect(postAttempts, 3);
    expect(find.text('Le nombre de places dépasse la capacité du véhicule.'), findsOneWidget);
  });
}
