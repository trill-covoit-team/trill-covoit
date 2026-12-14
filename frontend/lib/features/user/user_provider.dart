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

  bool _isUpdating = false;
  String? _updateErrorMessage;
  Map<String, dynamic>? _fieldErrors;

  UserProfile? get profile => _profile;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  bool get isUpdating => _isUpdating;
  String? get updateErrorMessage => _updateErrorMessage;
  Map<String, dynamic>? get fieldErrors => _fieldErrors;

  void clearUpdateError() {
    if (_updateErrorMessage == null && _fieldErrors == null) return;
    _updateErrorMessage = null;
    _fieldErrors = null;
    notifyListeners();
  }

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

  /// Met à jour le profil de l'utilisateur authentifié. Retourne `true` en cas de succès.
  Future<bool> updateProfile({
    String? firstName,
    String? lastName,
    String? bio,
  }) => _runUpdate(() async {
    _profile = await _apiService.updateMyProfile(
      firstName: firstName,
      lastName: lastName,
      bio: bio,
    );
  });

  /// Met à jour la photo de profil. Retourne `true` en cas de succès.
  Future<bool> updatePhoto({
    required List<int> bytes,
    required String filename,
  }) => _runUpdate(() async {
    _profile = await _apiService.updatePhoto(bytes: bytes, filename: filename);
  });

  /// Supprime la photo de profil. Retourne `true` en cas de succès.
  Future<bool> deletePhoto() => _runUpdate(() async {
    await _apiService.deletePhoto();
    _profile = _profile?.withoutPhoto();
  });

  Future<bool> _runUpdate(Future<void> Function() action) async {
    if (_isUpdating) return false;

    _isUpdating = true;
    _updateErrorMessage = null;
    _fieldErrors = null;
    notifyListeners();

    try {
      await action();
      return true;
    } on ApiException catch (e) {
      _updateErrorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      return false;
    } catch (_) {
      _updateErrorMessage = 'Une erreur inattendue est survenue.';
      return false;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }
}
