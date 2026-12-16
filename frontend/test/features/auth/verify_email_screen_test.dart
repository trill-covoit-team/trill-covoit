import 'dart:async';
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
import 'package:trill_covoit/features/auth/login_screen.dart';
import 'package:trill_covoit/features/auth/verify_email_screen.dart';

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

  testWidgets('Refuse un code incomplet sans appeler l’API', (tester) async {
    var apiCalled = false;
    final provider = createProvider((_) async {
      apiCalled = true;
      return http.Response('{}', 200);
    });

    await tester.pumpWidget(
      wrap(
        const VerifyEmailScreen(email: 'etudiant@univ-tlse3.fr'),
        provider,
      ),
    );

    await tester.enterText(find.byKey(const ValueKey('verify-digit-0')), '1');
    await tester.enterText(find.byKey(const ValueKey('verify-digit-1')), '2');
    await tester.tap(find.byKey(const ValueKey('verify-submit-button')));
    await tester.pump();

    expect(find.text('Veuillez saisir les 6 chiffres du code.'), findsOneWidget);
    expect(apiCalled, isFalse);
  });

  testWidgets(
    'Coller un code à 6 chiffres remplit les cases et valide automatiquement une seule fois',
    (tester) async {
      var callCount = 0;
      String? capturedPath;
      Map<String, dynamic>? capturedBody;

      final provider = createProvider((request) async {
        callCount++;
        capturedPath = request.url.path;
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'message':
                'Votre adresse email a été validée. Vous pouvez maintenant vous connecter.',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      provider.setPendingVerificationEmail('etudiant@univ-tlse3.fr');

      await tester.pumpWidget(
        wrap(
          const VerifyEmailScreen(email: 'etudiant@univ-tlse3.fr'),
          provider,
        ),
      );

      await tester.enterText(
        find.byKey(const ValueKey('verify-digit-0')),
        '123456',
      );
      await tester.pumpAndSettle();

      expect(callCount, 1);
      expect(capturedPath, '/auth/verify-email');
      expect(capturedBody, {
        'email': 'etudiant@univ-tlse3.fr',
        'code': '123456',
      });
      expect(provider.pendingVerificationEmail, isNull);
      expect(
        find.text(
          'Votre adresse email a été validée. Vous pouvez maintenant vous connecter.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('verify-done-button')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('verify-done-button')));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      final emailField = tester.widget<TextFormField>(
        find.byKey(const ValueKey('login-email-field')),
      );
      expect(emailField.controller!.text, 'etudiant@univ-tlse3.fr');
    },
  );

  testWidgets(
    'Un code refusé affiche l’erreur backend, vide les cases et permet de réessayer',
    (tester) async {
      var attempts = 0;
      final provider = createProvider((_) async {
        attempts++;
        if (attempts == 1) {
          return http.Response(
            jsonEncode({'message': 'Le code de validation est invalide ou expiré.'}),
            400,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(
          jsonEncode({'message': 'Email validé avec succès.'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      await tester.pumpWidget(
        wrap(
          const VerifyEmailScreen(email: 'etudiant@univ-tlse3.fr'),
          provider,
        ),
      );

      await tester.enterText(
        find.byKey(const ValueKey('verify-digit-0')),
        '000000',
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Le code de validation est invalide ou expiré.'),
        findsOneWidget,
      );
      for (var i = 0; i < 6; i++) {
        final field = tester.widget<TextField>(
          find.byKey(ValueKey('verify-digit-$i')),
        );
        expect(field.controller!.text, isEmpty);
      }

      // Nouvelle tentative avec le bon code
      await tester.enterText(
        find.byKey(const ValueKey('verify-digit-0')),
        '654321',
      );
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.text('Email validé avec succès.'), findsOneWidget);
    },
  );

  testWidgets('Bloque les doubles soumissions pendant le chargement', (
    tester,
  ) async {
    final completer = Completer<http.Response>();
    var callCount = 0;
    final provider = createProvider((_) {
      callCount++;
      return completer.future;
    });

    await tester.pumpWidget(
      wrap(
        const VerifyEmailScreen(email: 'etudiant@univ-tlse3.fr'),
        provider,
      ),
    );

    await tester.enterText(
      find.byKey(const ValueKey('verify-digit-0')),
      '123456',
    );
    await tester.pump();

    expect(callCount, 1);
    final submitButton = tester.widget<FilledButton>(
      find.byKey(const ValueKey('verify-submit-button')),
    );
    expect(submitButton.onPressed, isNull);

    completer.complete(
      http.Response(
        jsonEncode({'message': 'Email validé.'}),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Email validé.'), findsOneWidget);
  });
}
