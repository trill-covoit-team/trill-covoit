import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/core/network/api_exception.dart';
import 'package:trill_covoit/features/auth/auth_session.dart';

class AuthApiService {
  final ApiClient _client;

  AuthApiService({required ApiClient apiClient}) : _client = apiClient;

  /// Inscription d'un nouvel utilisateur.
  Future<String> register({
    required String email,
    required String password,
    required bool termsAccepted,
  }) async {
    final data = await _client.post(
      '/auth/register',
      body: {
        'email': email,
        'password': password,
        'termsAccepted': termsAccepted,
      },
      authenticated: false,
    );
    return _parseMessage(data, fallback: 'Compte créé avec succès.');
  }

  /// Validation de l'adresse email avec le code à 6 chiffres.
  Future<String> verifyEmail({
    required String email,
    required String code,
  }) async {
    final data = await _client.post(
      '/auth/verify-email',
      body: {
        'email': email,
        'code': code,
      },
      authenticated: false,
    );
    return _parseMessage(data, fallback: 'Email validé avec succès.');
  }

  /// Connexion de l'utilisateur.
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final data = await _client.post(
      '/auth/login',
      body: {
        'email': email,
        'password': password,
      },
      authenticated: false,
    );
    return _parseSession(data);
  }

  String _parseMessage(dynamic data, {required String fallback}) {
    if (data is! Map<String, dynamic>) {
      throw const ApiException(message: 'Réponse invalide du serveur.');
    }
    final message = data['message'];
    return message is String && message.trim().isNotEmpty ? message : fallback;
  }

  AuthSession _parseSession(dynamic data) {
    if (data is! Map<String, dynamic>) {
      throw const ApiException(message: 'Réponse invalide du serveur.');
    }
    try {
      return AuthSession.fromJson(data);
    } on FormatException {
      throw const ApiException(message: 'Réponse invalide du serveur.');
    }
  }
}
