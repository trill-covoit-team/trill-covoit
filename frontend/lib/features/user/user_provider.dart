import 'package:flutter/foundation.dart';
import 'package:trill_covoit/core/network/api_exception.dart';
import 'package:trill_covoit/features/user/user_api_service.dart';
import 'package:trill_covoit/features/user/user_profile.dart';

class UserProvider extends ChangeNotifier {
  final UserApiService _apiService;

  UserProvider({required UserApiService apiService}) : _apiService = apiService;

  UserProfile? _profile;
  bool _isLoading = false;
  String? _errorMessage;

  UserProfile? get profile => _profile;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Charge (ou recharge) le profil de l'utilisateur authentifié.
  Future<void> loadProfile() async {
    if (_isLoading) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _profile = await _apiService.getMyProfile();
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Une erreur inattendue est survenue.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
