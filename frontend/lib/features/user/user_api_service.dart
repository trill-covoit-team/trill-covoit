import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/core/network/api_exception.dart';
import 'package:trill_covoit/features/user/user_profile.dart';

class UserApiService {
  final ApiClient _client;

  UserApiService({required ApiClient apiClient}) : _client = apiClient;

  /// Récupère le profil complet de l'utilisateur authentifié.
  Future<UserProfile> getMyProfile() async {
    final data = await _client.get('/users/me');

    if (data is! Map<String, dynamic>) {
      throw const ApiException(message: 'Réponse invalide du serveur.');
    }

    try {
      return UserProfile.fromJson(data);
    } on FormatException {
      throw const ApiException(message: 'Réponse invalide du serveur.');
    }
  }
}
