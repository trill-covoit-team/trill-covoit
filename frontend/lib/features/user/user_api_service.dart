import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/core/network/api_exception.dart';
import 'package:trill_covoit/features/user/user_profile.dart';

class UserApiService {
  final ApiClient _client;

  UserApiService({required ApiClient apiClient}) : _client = apiClient;

  /// Récupère le profil complet de l'utilisateur authentifié.
  Future<UserProfile> getMyProfile() async {
    final data = await _client.get('/users/me');
    return _parseProfile(data);
  }

  /// Met à jour les champs fournis du profil.
  /// Les paramètres `null` sont omis du JSON ; `""` efface `lastName` ou `bio`.
  Future<UserProfile> updateMyProfile({
    String? firstName,
    String? lastName,
    String? bio,
  }) async {
    final body = <String, dynamic>{
      if (firstName != null) 'firstName': firstName.trim(),
      if (lastName != null) 'lastName': lastName.trim(),
      if (bio != null) 'bio': bio.trim(),
    };

    final data = await _client.patch('/users/me', body: body);
    return _parseProfile(data);
  }

  /// Met à jour la photo de profil.
  Future<UserProfile> updatePhoto({
    required List<int> bytes,
    required String filename,
  }) async {
    final data = await _client.putMultipart(
      '/users/me/photo',
      fieldName: 'file',
      bytes: bytes,
      filename: filename,
    );
    return _parseProfile(data);
  }

  /// Supprime la photo de profil.
  Future<void> deletePhoto() async {
    await _client.delete('/users/me/photo');
  }

  UserProfile _parseProfile(dynamic data) {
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
