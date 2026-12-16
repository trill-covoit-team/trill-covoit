import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/navigation/main_shell.dart';
import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/core/theme/app_theme.dart';
import 'package:trill_covoit/features/auth/auth_api_service.dart';
import 'package:trill_covoit/features/auth/auth_provider.dart';
import 'package:trill_covoit/features/auth/landing_screen.dart';
import 'package:trill_covoit/features/auth/login_screen.dart';
import 'package:trill_covoit/features/auth/register_screen.dart';
import 'package:trill_covoit/features/auth/verify_email_screen.dart';
import 'package:trill_covoit/features/user/edit_profile_screen.dart';
import 'package:trill_covoit/features/user/user_profile_screen.dart';
import 'package:trill_covoit/features/vehicles/vehicles_screen.dart';
import 'package:trill_covoit/main.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

  AuthProvider createProvider(MockClientHandler handler) {
    final apiClient = ApiClient(
      client: MockClient(handler),
      baseUrl: 'http://test.local',
    );
    return AuthProvider(apiService: AuthApiService(apiClient: apiClient));
  }

  Widget wrap(Widget child, AuthProvider provider) {
    return ChangeNotifierProvider<AuthProvider>.value(
      value: provider,
      child: MaterialApp(theme: AppTheme.light, home: child),
    );
  }

  testWidgets("Valide le formulaire côté client avant d'appeler l'API", (
    tester,
  ) async {
    var apiCalled = false;
    final provider = createProvider((_) async {
      apiCalled = true;
      return http.Response('{}', 200, headers: jsonHeaders);
    });

    await tester.pumpWidget(wrap(const LoginScreen(), provider));

    // Champs vides
    await tester.tap(find.byKey(const ValueKey('login-submit-button')));
    await tester.pump();
    expect(find.text("L'adresse email est obligatoire."), findsOneWidget);
    expect(find.text('Le mot de passe est obligatoire.'), findsOneWidget);
    expect(apiCalled, isFalse);

    // Email invalide
    await tester.enterText(
      find.byKey(const ValueKey('login-email-field')),
      'pas-un-email',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login-password-field')),
      '1234',
    );
    await tester.tap(find.byKey(const ValueKey('login-submit-button')));
    await tester.pump();
    expect(find.text("L'adresse email est invalide."), findsOneWidget);
    expect(apiCalled, isFalse);

    // Mot de passe > 72 octets UTF-8
    await tester.enterText(
      find.byKey(const ValueKey('login-email-field')),
      'etudiant@univ-tlse3.fr',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login-password-field')),
      'é' * 37,
    );
    await tester.tap(find.byKey(const ValueKey('login-submit-button')));
    await tester.pump();
    expect(find.text('Le mot de passe est trop long.'), findsOneWidget);
    expect(apiCalled, isFalse);
  });

  testWidgets('Affiche et masque le mot de passe et permet de passer à l’inscription', (
    tester,
  ) async {
    final provider = createProvider((_) async => http.Response('{}', 200));
    await tester.pumpWidget(wrap(const LoginScreen(), provider));

    TextField passwordInput() => tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const ValueKey('login-password-field')),
        matching: find.byType(TextField),
      ),
    );

    expect(passwordInput().obscureText, isTrue);
    await tester.tap(find.byKey(const ValueKey('login-password-visibility')));
    await tester.pump();
    expect(passwordInput().obscureText, isFalse);

    await tester.tap(find.byKey(const ValueKey('login-to-register-button')));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsOneWidget);
  });

  testWidgets('Affiche les erreurs 401 en cas d’échec de connexion', (
    tester,
  ) async {
    String? capturedPassword;
    final provider = createProvider((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      capturedPassword = body['password'] as String?;
      return http.Response(
        jsonEncode({
          'code': 'INVALID_CREDENTIALS',
          'message': "L'adresse email ou le mot de passe est incorrect.",
        }),
        401,
        headers: jsonHeaders,
      );
    });

    await tester.pumpWidget(wrap(const LoginScreen(), provider));

    // Un mot de passe court (< 8 caractères) doit quand même être transmis à l'API en connexion.
    await tester.enterText(
      find.byKey(const ValueKey('login-email-field')),
      'etudiant@univ-tlse3.fr',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login-password-field')),
      'court',
    );
    await tester.tap(find.byKey(const ValueKey('login-submit-button')));
    await tester.pumpAndSettle();

    expect(capturedPassword, 'court');
    expect(
      find.text("L'adresse email ou le mot de passe est incorrect."),
      findsOneWidget,
    );
    expect(provider.isAuthenticated, isFalse);
  });

  testWidgets(
    'Redirige automatiquement vers VerifyEmailScreen si l’API retourne 403',
    (tester) async {
      final provider = createProvider((_) async {
        return http.Response(
          jsonEncode({
            'code': 'EMAIL_NOT_VERIFIED',
            'message':
                'Veuillez valider votre adresse email avant de vous connecter.',
          }),
          403,
          headers: jsonHeaders,
        );
      });

      await tester.pumpWidget(wrap(const LoginScreen(), provider));

      await tester.enterText(
        find.byKey(const ValueKey('login-email-field')),
        'attente@univ-tlse3.fr',
      );
      await tester.enterText(
        find.byKey(const ValueKey('login-password-field')),
        'MotDePasse123!',
      );
      await tester.tap(find.byKey(const ValueKey('login-submit-button')));
      await tester.pumpAndSettle();

      expect(find.byType(VerifyEmailScreen), findsOneWidget);
      expect(find.text('attente@univ-tlse3.fr'), findsOneWidget);
      expect(
        find.text(
          'Veuillez valider votre adresse email avant de vous connecter.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Parcours complet : accueil -> connexion -> profil authentifié (Bearer) -> routes poussées -> déconnexion',
    (tester) async {
      String? profileAuthHeader;
      String? vehiclesAuthHeader;
      Map<String, dynamic>? loginBody;

      final mockClient = MockClient((request) async {
        if (request.url.path == '/auth/login' && request.method == 'POST') {
          loginBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'userId': 7,
              'email': 'camille@univ-tlse3.fr',
              'emailVerified': true,
              'accessToken': 'jwt-access-token',
              'tokenType': 'Bearer',
              'refreshToken': 'jwt-refresh-token',
              'message': 'Connexion réussie.',
            }),
            200,
            headers: jsonHeaders,
          );
        }

        if (request.url.path == '/users/me' && request.method == 'GET') {
          profileAuthHeader = request.headers['Authorization'];
          return http.Response(
            jsonEncode({
              'userId': 7,
              'email': 'camille@univ-tlse3.fr',
              'firstName': 'Camille',
              'lastName': 'Martin',
              'photoUrl': null,
              'bio': 'Covoitureuse quotidienne',
              'createdAt': '2026-10-12T09:00:00Z',
            }),
            200,
            headers: jsonHeaders,
          );
        }

        if (request.url.path == '/users/me/vehicles' &&
            request.method == 'GET') {
          vehiclesAuthHeader = request.headers['Authorization'];
          return http.Response(
            jsonEncode([
              {
                'vehicleId': 1,
                'brand': 'Peugeot',
                'model': '208',
                'passengerCapacity': 3,
              },
            ]),
            200,
            headers: jsonHeaders,
          );
        }

        return http.Response(
          jsonEncode({'message': 'Non trouvé'}),
          404,
          headers: jsonHeaders,
        );
      });

      final authProvider = AuthProvider(
        apiService: AuthApiService(
          apiClient: ApiClient(client: mockClient, baseUrl: 'http://test.local'),
        ),
      );

      await tester.pumpWidget(
        MainApp(
          authProvider: authProvider,
          apiClientBuilder: (tokenProvider) => ApiClient(
            client: mockClient,
            baseUrl: 'http://test.local',
            tokenProvider: tokenProvider,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Accueil -> Connexion
      expect(find.byType(LandingScreen), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('landing-login-button')));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);

      // 2. Connexion
      await tester.enterText(
        find.byKey(const ValueKey('login-email-field')),
        '  camille@univ-tlse3.fr  ',
      );
      await tester.enterText(
        find.byKey(const ValueKey('login-password-field')),
        'MotDePasse123!',
      );
      await tester.tap(find.byKey(const ValueKey('login-submit-button')));
      await tester.pumpAndSettle();

      expect(loginBody, {
        'email': 'camille@univ-tlse3.fr',
        'password': 'MotDePasse123!',
      });
      expect(authProvider.isAuthenticated, isTrue);

      // 3. Espace authentifié : arrivée sur MainShell puis bascule sur Profil
      expect(find.byType(MainShell), findsOneWidget);
      expect(profileAuthHeader, isNull);

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Profil'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(UserProfileScreen), findsOneWidget);
      expect(profileAuthHeader, 'Bearer jwt-access-token');
      expect(find.text('Camille Martin'), findsOneWidget);

      // 3b. Les routes poussées (EditProfileScreen et VehiclesScreen) ont accès aux providers
      await tester.tap(find.byTooltip('Modifier le profil'));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfileScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mes véhicules'));
      await tester.pumpAndSettle();
      expect(find.byType(VehiclesScreen), findsOneWidget);
      expect(vehiclesAuthHeader, 'Bearer jwt-access-token');
      expect(find.text('Peugeot 208'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 4. Déconnexion -> retour propre sur LandingScreen
      await tester.tap(find.byKey(const ValueKey('profile-logout-button')));
      await tester.pumpAndSettle();

      expect(authProvider.isAuthenticated, isFalse);
      expect(find.byType(LandingScreen), findsOneWidget);
      expect(
        Navigator.of(tester.element(find.byType(LandingScreen))).canPop(),
        isFalse,
      );
    },
  );
}
