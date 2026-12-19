import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/core/theme/app_theme.dart';
import 'package:trill_covoit/features/auth/auth_api_service.dart';
import 'package:trill_covoit/features/auth/auth_provider.dart';
import 'package:trill_covoit/features/auth/legal_texts.dart';
import 'package:trill_covoit/features/auth/register_screen.dart';
import 'package:trill_covoit/features/auth/verify_email_screen.dart';
import 'package:trill_covoit/main.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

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

  testWidgets("Valide le formulaire côté client avant tout appel API", (
    tester,
  ) async {
    var apiCalled = false;
    final provider = createProvider((_) async {
      apiCalled = true;
      return http.Response('{}', 201);
    });

    await tester.pumpWidget(wrap(const RegisterScreen(), provider));

    // Champs vides + conditions non acceptées
    await tester.tap(find.byKey(const ValueKey('register-submit-button')));
    await tester.pump();
    expect(find.text("L'adresse email est obligatoire."), findsOneWidget);
    expect(find.text('Le mot de passe est obligatoire.'), findsOneWidget);
    expect(
      find.text("Vous devez accepter les conditions d'utilisation."),
      findsOneWidget,
    );
    expect(apiCalled, isFalse);

    // Email invalide + mot de passe trop court (< 8)
    await tester.enterText(
      find.byKey(const ValueKey('register-email-field')),
      'invalide',
    );
    await tester.enterText(
      find.byKey(const ValueKey('register-password-field')),
      '1234567',
    );
    await tester.tap(find.byKey(const ValueKey('register-submit-button')));
    await tester.pump();
    expect(find.text("L'adresse email est invalide."), findsOneWidget);
    expect(
      find.text('Le mot de passe doit contenir au moins 8 caractères.'),
      findsOneWidget,
    );
    expect(apiCalled, isFalse);

    // Mot de passe > 72 octets UTF-8 (é = 2 octets, 37 * 2 = 74 octets)
    await tester.enterText(
      find.byKey(const ValueKey('register-email-field')),
      'etudiant@univ-tlse3.fr',
    );
    await tester.enterText(
      find.byKey(const ValueKey('register-password-field')),
      'é' * 37,
    );
    await tester.tap(find.byKey(const ValueKey('register-terms-checkbox')));
    await tester.tap(find.byKey(const ValueKey('register-submit-button')));
    await tester.pump();
    expect(find.text('Le mot de passe est trop long.'), findsOneWidget);
    expect(apiCalled, isFalse);
  });

  testWidgets('Affiche et masque le mot de passe et met à jour la sécurité', (
    tester,
  ) async {
    final provider = createProvider((_) async => http.Response('{}', 200));
    await tester.pumpWidget(wrap(const RegisterScreen(), provider));

    expect(find.textContaining('Sécurité'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('register-password-field')),
      'abc',
    );
    await tester.pump();
    expect(find.text('Sécurité : Faible'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('register-password-field')),
      'motdepasse',
    );
    await tester.pump();
    expect(find.text('Sécurité : Moyenne'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('register-password-field')),
      'MotDePasse123!',
    );
    await tester.pump();
    expect(find.text('Sécurité : Forte'), findsOneWidget);

    TextField passwordInput() => tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const ValueKey('register-password-field')),
        matching: find.byType(TextField),
      ),
    );

    expect(passwordInput().obscureText, isTrue);
    await tester.tap(find.byKey(const ValueKey('register-password-visibility')));
    await tester.pump();
    expect(passwordInput().obscureText, isFalse);
  });

  testWidgets('Affiche les erreurs backend et fieldErrors en cas d’échec', (
    tester,
  ) async {
    final provider = createProvider((_) async {
      return http.Response(
        jsonEncode({
          'message': 'Certains champs sont invalides.',
          'fieldErrors': {'email': 'Cet email est déjà utilisé.'},
        }),
        409,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    await tester.pumpWidget(wrap(const RegisterScreen(), provider));

    await tester.enterText(
      find.byKey(const ValueKey('register-email-field')),
      'deja@univ-tlse3.fr',
    );
    await tester.enterText(
      find.byKey(const ValueKey('register-password-field')),
      'MotDePasse123!',
    );
    await tester.tap(find.byKey(const ValueKey('register-terms-checkbox')));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('register-submit-button')));
    await tester.pumpAndSettle();

    expect(find.text('Certains champs sont invalides.'), findsOneWidget);
    expect(find.text('Cet email est déjà utilisé.'), findsOneWidget);
    expect(find.byType(VerifyEmailScreen), findsNothing);
  });

  testWidgets(
    'Parcours complet depuis l’accueil vers l’inscription puis la validation email',
    (tester) async {
      Map<String, dynamic>? capturedBody;
      String? capturedPath;
      final provider = createProvider((request) async {
        capturedPath = request.url.path;
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'message':
                'Votre compte a été créé. Un code de validation vous a été envoyé par email.',
          }),
          201,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      await tester.pumpWidget(MainApp(authProvider: provider));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('landing-start-button')));
      await tester.pumpAndSettle();
      expect(find.byType(RegisterScreen), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('register-email-field')),
        '  etudiant@univ-tlse3.fr  ',
      );
      await tester.enterText(
        find.byKey(const ValueKey('register-password-field')),
        'MotDePasse123!',
      );
      await tester.tap(find.byKey(const ValueKey('register-terms-checkbox')));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('register-submit-button')));
      await tester.pumpAndSettle();

      expect(capturedPath, '/auth/register');
      expect(capturedBody, {
        'email': 'etudiant@univ-tlse3.fr',
        'password': 'MotDePasse123!',
        'termsAccepted': true,
      });
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
      expect(find.text('etudiant@univ-tlse3.fr'), findsOneWidget);
      expect(
        find.text(
          'Votre compte a été créé. Un code de validation vous a été envoyé par email.',
        ),
        findsOneWidget,
      );
      // Vérifie aussi que les textes légaux restent définis.
      expect(LegalTexts.terms, isNotEmpty);
      expect(LegalTexts.privacy, isNotEmpty);
    },
  );
}
