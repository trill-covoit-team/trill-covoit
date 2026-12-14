import 'package:flutter_test/flutter_test.dart';
import 'package:trill_covoit/features/auth/auth_session.dart';

void main() {
  group('AuthSession', () {
    test('Désérialise correctement une session plate valide', () {
      final json = {
        'accessToken': 'jwt-token-123',
        'refreshToken': 'refresh-token-456',
        'tokenType': 'Bearer',
        'userId': 5,
        'email': 'user@univ.fr',
        'emailVerified': true,
      };

      final session = AuthSession.fromJson(json);

      expect(session.accessToken, 'jwt-token-123');
      expect(session.refreshToken, 'refresh-token-456');
      expect(session.tokenType, 'Bearer');
      expect(session.userId, 5);
      expect(session.email, 'user@univ.fr');
      expect(session.emailVerified, isTrue);
      expect(session.isAuthenticated, isTrue);
    });

    test('Utilise Bearer par défaut si tokenType est absent ou vide', () {
      final session = AuthSession.fromJson({
        'accessToken': 'jwt-token-123',
        'refreshToken': 'refresh-token-456',
        'userId': '42',
        'email': 'user@univ.fr',
        'emailVerified': false,
      });

      expect(session.tokenType, 'Bearer');
      expect(session.userId, 42);
      expect(session.emailVerified, isFalse);
    });

    test('Rejette un JSON avec accessToken manquant ou vide', () {
      expect(
        () => AuthSession.fromJson({
          'refreshToken': 'refresh-token-456',
          'userId': 1,
          'email': 'a@univ.fr',
          'emailVerified': true,
        }),
        throwsA(isA<FormatException>()),
      );

      expect(
        () => AuthSession.fromJson({
          'accessToken': '   ',
          'refreshToken': 'refresh-token-456',
          'userId': 1,
          'email': 'a@univ.fr',
          'emailVerified': true,
        }),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejette un JSON avec refreshToken manquant ou vide', () {
      expect(
        () => AuthSession.fromJson({
          'accessToken': 'jwt-token-123',
          'userId': 1,
          'email': 'a@univ.fr',
          'emailVerified': true,
        }),
        throwsA(isA<FormatException>()),
      );

      expect(
        () => AuthSession.fromJson({
          'accessToken': 'jwt-token-123',
          'refreshToken': '   ',
          'userId': 1,
          'email': 'a@univ.fr',
          'emailVerified': true,
        }),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejette un JSON sans userId valide', () {
      expect(
        () => AuthSession.fromJson({
          'accessToken': 'jwt-token-123',
          'refreshToken': 'refresh-token-456',
          'email': 'test@univ.fr',
          'emailVerified': true,
        }),
        throwsA(isA<FormatException>()),
      );

      expect(
        () => AuthSession.fromJson({
          'accessToken': 'jwt-token-123',
          'refreshToken': 'refresh-token-456',
          'userId': 'invalid_id',
          'email': 'test@univ.fr',
          'emailVerified': true,
        }),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejette un JSON sans email ou vide', () {
      expect(
        () => AuthSession.fromJson({
          'accessToken': 'jwt-token-123',
          'refreshToken': 'refresh-token-456',
          'userId': 1,
          'emailVerified': true,
        }),
        throwsA(isA<FormatException>()),
      );

      expect(
        () => AuthSession.fromJson({
          'accessToken': 'jwt-token-123',
          'refreshToken': 'refresh-token-456',
          'userId': 1,
          'email': '   ',
          'emailVerified': true,
        }),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejette un JSON sans emailVerified booléen', () {
      expect(
        () => AuthSession.fromJson({
          'accessToken': 'jwt-token-123',
          'refreshToken': 'refresh-token-456',
          'userId': 1,
          'email': 'test@univ.fr',
        }),
        throwsA(isA<FormatException>()),
      );

      expect(
        () => AuthSession.fromJson({
          'accessToken': 'jwt-token-123',
          'refreshToken': 'refresh-token-456',
          'userId': 1,
          'email': 'test@univ.fr',
          'emailVerified': 'true',
        }),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
