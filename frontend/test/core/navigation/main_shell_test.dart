import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/location/geocoding_service.dart';
import 'package:trill_covoit/core/navigation/main_shell.dart';
import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/core/theme/app_theme.dart';
import 'package:trill_covoit/features/trips/create_trip_screen.dart';
import 'package:trill_covoit/features/trips/my_trips_screen.dart';
import 'package:trill_covoit/features/trips/search_trips_screen.dart';
import 'package:trill_covoit/features/trips/trip_api_service.dart';
import 'package:trill_covoit/features/trips/trip_provider.dart';
import 'package:trill_covoit/features/user/user_api_service.dart';
import 'package:trill_covoit/features/user/user_profile_screen.dart';
import 'package:trill_covoit/features/user/user_provider.dart';
import 'package:trill_covoit/features/vehicles/vehicle_api_service.dart';
import 'package:trill_covoit/features/vehicles/vehicle_provider.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const baseUrl = 'http://test.local';
  const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

  Widget buildApp(MockClientHandler handler, {VoidCallback? onLogout}) {
    final mockClient = MockClient(handler);
    final apiClient = ApiClient(
      client: mockClient,
      baseUrl: baseUrl,
      tokenProvider: () => 'jwt-test-token',
    );
    return MultiProvider(
      providers: [
        Provider<GeocodingService>.value(
          value: GeocodingService(client: mockClient),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              UserProvider(apiService: UserApiService(apiClient: apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => VehicleProvider(
            apiService: VehicleApiService(apiClient: apiClient),
          ),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              TripProvider(apiService: TripApiService(apiClient: apiClient)),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: MainShell(onLogout: onLogout),
      ),
    );
  }

  Finder navItem(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  testWidgets(
    'Affiche les 4 destinations, permet de changer d\'onglet et charge les écrans à la demande',
    (tester) async {
      var profileRequests = 0;
      var vehiclesRequests = 0;
      var tripsRequests = 0;

      await tester.pumpWidget(
        buildApp((request) async {
          if (request.method == 'GET' && request.url.path == '/users/me') {
            profileRequests++;
            return http.Response(
              jsonEncode({
                'userId': 1,
                'email': 'camille@univ-tlse3.fr',
                'firstName': 'Camille',
                'lastName': 'Martin',
                'bio': null,
                'photoUrl': null,
                'createdAt': '2026-01-15T10:00:00Z',
              }),
              200,
              headers: jsonHeaders,
            );
          }
          if (request.method == 'GET' &&
              request.url.path == '/users/me/vehicles') {
            vehiclesRequests++;
            return http.Response(
              jsonEncode([
                {
                  'vehicleId': 1,
                  'brand': 'Peugeot',
                  'model': '208',
                  'passengerCapacity': 4,
                  'status': 'ACTIVE',
                },
              ]),
              200,
              headers: jsonHeaders,
            );
          }
          if (request.method == 'GET' &&
              request.url.path == '/users/me/trips') {
            tripsRequests++;
            return http.Response(
              jsonEncode([]),
              200,
              headers: jsonHeaders,
            );
          }
          return http.Response(
            jsonEncode({'message': 'Non trouvé'}),
            404,
            headers: jsonHeaders,
          );
        }),
      );
      await tester.pumpAndSettle();

      // Les 4 destinations sont affichées dans la NavigationBar.
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(navItem('Rechercher'), findsOneWidget);
      expect(navItem('Publier'), findsOneWidget);
      expect(navItem('Mes trajets'), findsOneWidget);
      expect(navItem('Profil'), findsOneWidget);

      // Onglet 0 (Rechercher) actif par défaut, sans charger le profil.
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
      expect(find.byType(SearchTripsScreen), findsOneWidget);
      expect(find.text('Rechercher un trajet'), findsOneWidget);
      expect(profileRequests, 0);

      // Onglet 1 : Publier (charge les véhicules à la première visite)
      await tester.tap(navItem('Publier'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      expect(find.byType(CreateTripScreen), findsOneWidget);
      expect(find.text('Publier un trajet'), findsOneWidget);
      expect(vehiclesRequests, 1);
      expect(profileRequests, 0);

      // Onglet 2 : Mes trajets (chargé à la première visite)
      await tester.tap(navItem('Mes trajets'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
      );
      expect(find.byType(MyTripsScreen), findsOneWidget);
      expect(find.text('Aucun trajet publié'), findsOneWidget);
      expect(tripsRequests, 1);
      expect(profileRequests, 0);

      // Onglet 3 : Profil (chargé à la première visite)
      await tester.tap(navItem('Profil'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        3,
      );
      expect(find.byType(UserProfileScreen), findsOneWidget);
      expect(find.text('Camille Martin'), findsOneWidget);
      expect(profileRequests, 1);

      // Aller-retour sur Rechercher -> Publier -> Mes trajets -> Profil : l'état est préservé (pas de nouvel appel).
      await tester.tap(navItem('Rechercher'));
      await tester.pumpAndSettle();
      await tester.tap(navItem('Publier'));
      await tester.pumpAndSettle();
      await tester.tap(navItem('Mes trajets'));
      await tester.pumpAndSettle();
      await tester.tap(navItem('Profil'));
      await tester.pumpAndSettle();
      expect(vehiclesRequests, 1);
      expect(tripsRequests, 1);
      expect(profileRequests, 1);
    },
  );
}
