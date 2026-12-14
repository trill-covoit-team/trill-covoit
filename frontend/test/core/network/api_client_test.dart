import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/core/network/api_exception.dart';

void main() {
  const baseUrl = 'http://test.local';

  group('ApiClient', () {
    test('Exécute un appel GET et retourne un objet JSON décodé', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.toString(), '$baseUrl/users/me');
        expect(request.headers['Accept'], 'application/json');
        expect(request.headers.containsKey('Authorization'), isFalse);

        return http.Response(
          jsonEncode({'userId': 1, 'email': 'etudiant@univ-tlse3.fr'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final client = ApiClient(client: mockClient, baseUrl: baseUrl);
      final result = await client.get('/users/me') as Map<String, dynamic>;

      expect(result['userId'], 1);
      expect(result['email'], 'etudiant@univ-tlse3.fr');
    });

    test('Supporte une réponse JSON de type List', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode([
            {'id': 1},
            {'id': 2},
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final client = ApiClient(client: mockClient, baseUrl: baseUrl);
      final result = await client.get('/rides') as List<dynamic>;

      expect(result, hasLength(2));
      expect((result.first as Map<String, dynamic>)['id'], 1);
    });

    test('Retourne null sur une réponse 204 No Content', () async {
      final mockClient = MockClient((request) async {
        return http.Response('', 204);
      });

      final client = ApiClient(client: mockClient, baseUrl: baseUrl);
      final result = await client.get('/empty');

      expect(result, isNull);
    });

    test('Exécute un appel POST et retourne le corps JSON décodé', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.toString(), '$baseUrl/test');
        expect(request.headers['Content-Type'], contains('application/json'));
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['key'], 'value');

        return http.Response(
          jsonEncode({'success': true}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final client = ApiClient(client: mockClient, baseUrl: baseUrl);
      final result =
          await client.post('/test', body: {'key': 'value'})
              as Map<String, dynamic>;

      expect(result['success'], isTrue);
    });

    test('Injecte le header Authorization Bearer via tokenProvider', () async {
      String? currentToken = 'jwt-token-123';

      final mockClient = MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer jwt-token-123');
        return http.Response(jsonEncode({'ok': true}), 200);
      });

      final client = ApiClient(
        client: mockClient,
        baseUrl: baseUrl,
        tokenProvider: () => currentToken,
      );

      await client.get('/users/me');
    });

    test(
      'N\'envoie pas Authorization si tokenProvider retourne null ou vide',
      () async {
        final mockClient = MockClient((request) async {
          expect(request.headers.containsKey('Authorization'), isFalse);
          return http.Response(jsonEncode({'ok': true}), 200);
        });

        final client = ApiClient(
          client: mockClient,
          baseUrl: baseUrl,
          tokenProvider: () => '   ',
        );

        await client.get('/public');
      },
    );

    test('N\'envoie pas Authorization si authenticated est false', () async {
      final mockClient = MockClient((request) async {
        expect(request.headers.containsKey('Authorization'), isFalse);
        return http.Response(jsonEncode({'ok': true}), 200);
      });

      final client = ApiClient(
        client: mockClient,
        baseUrl: baseUrl,
        tokenProvider: () => 'jwt-token-123',
      );

      await client.post('/auth/login', body: {}, authenticated: false);
    });

    test(
      'Lève ApiException sans statut HTTP (null) en cas de timeout',
      () async {
        final mockClient = MockClient((request) async {
          throw TimeoutException('Timeout');
        });

        final client = ApiClient(client: mockClient, baseUrl: baseUrl);

        expect(
          () => client.post('/timeout'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', isNull)
                .having(
                  (e) => e.message,
                  'message',
                  contains("délai d'attente"),
                ),
          ),
        );
      },
    );

    test(
      'Lève ApiException sans statut HTTP (null) en cas d\'erreur réseau (ClientException)',
      () async {
        final mockClient = MockClient((request) async {
          throw http.ClientException('Connexion impossible');
        });

        final client = ApiClient(client: mockClient, baseUrl: baseUrl);

        expect(
          () => client.post('/client-error'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', isNull)
                .having(
                  (e) => e.message,
                  'message',
                  contains('Impossible de joindre le serveur'),
                ),
          ),
        );
      },
    );

    test(
      'Transmet statusCode, message, errorCode et fieldErrors sur erreur HTTP JSON',
      () async {
        final mockClient = MockClient((request) async {
          return http.Response(
            jsonEncode({
              'code': 'VALIDATION_ERROR',
              'message': 'Données erronées',
              'fieldErrors': {'email': 'Format invalide'},
            }),
            400,
            headers: {'content-type': 'application/json'},
          );
        });

        final client = ApiClient(client: mockClient, baseUrl: baseUrl);

        expect(
          () => client.post('/bad-request'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 400)
                .having((e) => e.errorCode, 'errorCode', 'VALIDATION_ERROR')
                .having((e) => e.message, 'message', 'Données erronées')
                .having((e) => e.fieldErrors, 'fieldErrors', {
                  'email': 'Format invalide',
                }),
          ),
        );
      },
    );

    test(
      'Utilise le message par défaut français si le champ message est absent',
      () async {
        final mockClient = MockClient((request) async {
          return http.Response(
            jsonEncode({'error': 'Internal Server Error'}),
            500,
            headers: {'content-type': 'application/json'},
          );
        });

        final client = ApiClient(client: mockClient, baseUrl: baseUrl);

        expect(
          () => client.post('/server-error'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 500)
                .having(
                  (e) => e.message,
                  'message',
                  'Une erreur est survenue (500)',
                ),
          ),
        );
      },
    );

    test(
      'Normalise en ApiException une erreur HTTP avec corps vide (ex: 401)',
      () async {
        final mockClient = MockClient((request) async {
          return http.Response('', 401);
        });

        final client = ApiClient(client: mockClient, baseUrl: baseUrl);

        expect(
          () => client.get('/users/me'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 401)
                .having(
                  (e) => e.message,
                  'message',
                  'Une erreur est survenue (401)',
                ),
          ),
        );
      },
    );

    test(
      'Normalise en ApiException une erreur HTTP avec corps non-JSON (ex: HTML 502)',
      () async {
        final mockClient = MockClient((request) async {
          return http.Response(
            '<html><body>Bad Gateway</body></html>',
            502,
            headers: {'content-type': 'text/html'},
          );
        });

        final client = ApiClient(client: mockClient, baseUrl: baseUrl);

        expect(
          () => client.get('/users/me'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 502)
                .having(
                  (e) => e.message,
                  'message',
                  'Une erreur est survenue (502)',
                ),
          ),
        );
      },
    );

    test(
      'Normalise en ApiException une réponse 2xx contenant un JSON invalide',
      () async {
        final mockClient = MockClient((request) async {
          return http.Response(
            'bad json content',
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final client = ApiClient(client: mockClient, baseUrl: baseUrl);

        expect(
          () => client.post('/invalid-json'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 200)
                .having(
                  (e) => e.message,
                  'message',
                  'Réponse invalide du serveur.',
                ),
          ),
        );
      },
    );
  });
}
