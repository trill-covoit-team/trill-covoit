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
import 'package:trill_covoit/features/trips/search_trips_screen.dart';
import 'package:trill_covoit/features/trips/trip_api_service.dart';
import 'package:trill_covoit/features/trips/trip_detail_screen.dart';
import 'package:trill_covoit/features/trips/trip_provider.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const baseUrl = 'http://test.local';
  const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
  final fixedNow = DateTime(2027, 1, 10, 9, 0);

  http.Response jsonResponse(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status, headers: jsonHeaders);

  Map<String, dynamic> tripJson({
    int id = 42,
    String departure = 'Place de la Mairie 31170 Tournefeuille',
    String arrival = 'I.U.T. Rangueil, 31000 Toulouse',
    String datetime = '2027-01-15T07:30:00Z',
    int offeredSeats = 3,
    int availableSeats = 2,
    double pricePerSeat = 2.50,
    String driverFirstName = 'Camille',
    String driverLastName = 'Martin',
  }) => {
    'tripId': id,
    'departureAddress': departure,
    'departureLat': 43.5832,
    'departureLng': 1.3457,
    'arrivalAddress': arrival,
    'arrivalLat': 43.570548,
    'arrivalLng': 1.464745,
    'departureDatetime': datetime,
    'offeredSeats': offeredSeats,
    'availableSeats': availableSeats,
    'distanceKm': 12.15,
    'durationMinutes': 16,
    'estimatedTotalCost': 2.43,
    'pricePerSeat': pricePerSeat,
    'pricingRule': '0,20 €/km (hors péages), réparti entre le conducteur et les places proposées.',
    'status': 'PUBLISHED',
    'driver': {
      'userId': 7,
      'firstName': driverFirstName,
      'lastName': driverLastName,
      'photoUrl': null,
      'bio': null,
      'createdAt': '2026-10-15T10:00:00Z',
    },
    'vehicle': {
      'vehicleId': 1,
      'brand': 'Peugeot',
      'model': '208',
      'passengerCapacity': 4,
      'status': 'ACTIVE',
    },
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
        ChangeNotifierProvider<TripProvider>.value(value: tripProvider),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: SearchTripsScreen(nowProvider: () => fixedNow),
      ),
    );
    return (app: app, tripProvider: tripProvider);
  }

  Future<void> fillRequiredCriteria(WidgetTester tester) async {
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

    await tester.tap(find.text('Sélectionner'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  Future<void> tapSearch(WidgetTester tester) async {
    final button = find.byKey(const ValueKey('search-trips-submit'));
    await tester.scrollUntilVisible(button, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('Validation client : bloque une recherche sans départ, arrivée ou date', (
    tester,
  ) async {
    var searchCalls = 0;
    final harness = buildApp((request) async {
      if (request.url.host == 'data.geopf.fr') return ignHandler(request);
      if (request.method == 'GET' && request.url.path == '/trips') {
        searchCalls++;
        return jsonResponse([]);
      }
      return jsonResponse({'message': 'Non trouvé'}, 404);
    });

    await tester.pumpWidget(harness.app);
    await tester.pumpAndSettle();

    await tapSearch(tester);

    expect(searchCalls, 0);
    expect(find.text('Le point de départ est obligatoire.'), findsOneWidget);
    expect(find.text("Le point d'arrivée est obligatoire."), findsOneWidget);
    expect(find.text('La date du trajet est obligatoire.'), findsOneWidget);
  });

  testWidgets(
    'Recherche nominale : envoie GET /trips avec coordonnées et date, affiche les trajets et ouvre TripDetailScreen',
    (tester) async {
      Map<String, String>? capturedQuery;

      final harness = buildApp((request) async {
        if (request.url.host == 'data.geopf.fr') return ignHandler(request);
        if (request.method == 'GET' && request.url.path == '/trips') {
          expect(request.headers['Authorization'], 'Bearer jwt-test-token');
          capturedQuery = request.url.queryParameters;
          return jsonResponse([
            tripJson(id: 42, driverFirstName: 'Camille', driverLastName: 'Martin', pricePerSeat: 2.50),
            tripJson(
              id: 43,
              datetime: '2027-01-15T10:00:00Z',
              driverFirstName: 'Lucas',
              driverLastName: 'Dupont',
              pricePerSeat: 3.10,
              availableSeats: 1,
            ),
          ]);
        }
        if (request.method == 'GET' && request.url.path == '/trips/42') {
          return jsonResponse(tripJson(id: 42));
        }
        return jsonResponse({'message': 'Non trouvé'}, 404);
      });

      await tester.pumpWidget(harness.app);
      await tester.pumpAndSettle();

      await fillRequiredCriteria(tester);
      await tapSearch(tester);

      expect(capturedQuery, {
        'departureLat': '43.5832',
        'departureLng': '1.3457',
        'arrivalLat': '43.570548',
        'arrivalLng': '1.464745',
        'date': '2027-01-15',
      });

      expect(find.text('2 trajets trouvés'), findsOneWidget);
      expect(find.text('Camille Martin'), findsOneWidget);
      expect(find.text('2,50 € / place'), findsOneWidget);
      expect(find.text('Lucas Dupont'), findsOneWidget);

      await tester.tap(find.text('Camille Martin'));
      await tester.pumpAndSettle();

      expect(find.byType(TripDetailScreen), findsOneWidget);
    },
  );

  testWidgets(
    'Filtres combinés : heure, marge horaire, prix max, places min et rayon sont transmis dans la requête',
    (tester) async {
      final capturedQueries = <Map<String, String>>[];

      final harness = buildApp((request) async {
        if (request.url.host == 'data.geopf.fr') return ignHandler(request);
        if (request.method == 'GET' && request.url.path == '/trips') {
          capturedQueries.add(request.url.queryParameters);
          return jsonResponse([tripJson(id: 99, pricePerSeat: 4.00, availableSeats: 2)]);
        }
        return jsonResponse({'message': 'Non trouvé'}, 404);
      });

      await tester.pumpWidget(harness.app);
      await tester.pumpAndSettle();

      await fillRequiredCriteria(tester);

      // Choisir une heure (défaut 08:00) puis changer la marge à ±30 min
      await tester.tap(find.text('Optionnel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.text('Marge horaire'), findsOneWidget);
      await tester.tap(find.text('±30 min'));
      await tester.pumpAndSettle();

      // Ouvrir les filtres optionnels : prix max, places min et rayon
      await tester.tap(find.byKey(const ValueKey('search-toggle-filters')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const ValueKey('search-max-price-field')), '4,50');
      await tester.pumpAndSettle();

      final addSeats = find.byTooltip('Augmenter le nombre minimal de places');
      await tester.ensureVisible(addSeats);
      await tester.tap(addSeats);
      await tester.pumpAndSettle();

      final radiusChip = find.text('10 km');
      await tester.ensureVisible(radiusChip);
      await tester.tap(radiusChip);
      await tester.pumpAndSettle();

      await tapSearch(tester);

      expect(capturedQueries, hasLength(1));
      expect(capturedQueries.single, {
        'departureLat': '43.5832',
        'departureLng': '1.3457',
        'arrivalLat': '43.570548',
        'arrivalLng': '1.464745',
        'date': '2027-01-15',
        'departureTime': '08:00',
        'timeMarginMinutes': '30',
        'radiusKm': '10.0',
        'maxPrice': '4.50',
        'minSeats': '2',
      });
      expect(find.text('1 trajet trouvé'), findsOneWidget);

      // Effacer l'heure retire departureTime et timeMarginMinutes de la requête suivante
      final clearTime = find.byTooltip("Effacer l'heure");
      await tester.scrollUntilVisible(clearTime, -200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(clearTime);
      await tester.tap(clearTime);
      await tester.pumpAndSettle();

      expect(find.text('Marge horaire'), findsNothing);
      await tapSearch(tester);

      expect(capturedQueries, hasLength(2));
      expect(capturedQueries.last.containsKey('departureTime'), isFalse);
      expect(capturedQueries.last.containsKey('timeMarginMinutes'), isFalse);
      expect(capturedQueries.last['maxPrice'], '4.50');
      expect(capturedQueries.last['minSeats'], '2');
      expect(capturedQueries.last['radiusKm'], '10.0');
    },
  );

  testWidgets('Aucun résultat : affiche exactement « Aucun trajet ne correspond à votre recherche »', (
    tester,
  ) async {
    final harness = buildApp((request) async {
      if (request.url.host == 'data.geopf.fr') return ignHandler(request);
      if (request.method == 'GET' && request.url.path == '/trips') {
        return jsonResponse([]);
      }
      return jsonResponse({'message': 'Non trouvé'}, 404);
    });

    await tester.pumpWidget(harness.app);
    await tester.pumpAndSettle();

    await fillRequiredCriteria(tester);
    await tapSearch(tester);

    expect(find.text('Aucun trajet ne correspond à votre recherche'), findsOneWidget);
  });

  testWidgets('Validation prix max invalide et affichage des erreurs API 400 / 500', (
    tester,
  ) async {
    var searchCalls = 0;
    late http.Response nextResponse;

    final harness = buildApp((request) async {
      if (request.url.host == 'data.geopf.fr') return ignHandler(request);
      if (request.method == 'GET' && request.url.path == '/trips') {
        searchCalls++;
        return nextResponse;
      }
      return jsonResponse({'message': 'Non trouvé'}, 404);
    });

    await tester.pumpWidget(harness.app);
    await tester.pumpAndSettle();

    await fillRequiredCriteria(tester);

    // Prix négatif bloqué côté client
    await tester.tap(find.byKey(const ValueKey('search-toggle-filters')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('search-max-price-field')), '-5');
    await tapSearch(tester);
    expect(searchCalls, 0);
    expect(find.text('Entrez un prix maximal valide (supérieur ou égal à 0).'), findsOneWidget);

    // Prix valide puis erreur API 400 avec fieldErrors
    await tester.enterText(find.byKey(const ValueKey('search-max-price-field')), '5');
    nextResponse = jsonResponse({
      'code': 'VALIDATION_ERROR',
      'message': 'Certaines informations sont invalides.',
      'fieldErrors': {'date': 'Format ou valeur invalide pour ce champ.'},
    }, 400);
    await tapSearch(tester);

    expect(searchCalls, 1);
    expect(find.text('Certaines informations sont invalides.'), findsOneWidget);
    expect(find.text('Format ou valeur invalide pour ce champ.'), findsOneWidget);

    // Erreur serveur 500
    nextResponse = jsonResponse({'message': 'Erreur interne du serveur.'}, 500);
    await tapSearch(tester);

    expect(searchCalls, 2);
    expect(find.text('Erreur interne du serveur.'), findsOneWidget);
  });
}
