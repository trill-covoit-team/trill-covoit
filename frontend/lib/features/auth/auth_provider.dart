import 'package:flutter/foundation.dart';
import 'package:trill_covoit/core/network/api_exception.dart';
import 'package:trill_covoit/features/auth/auth_api_service.dart';
import 'package:trill_covoit/features/auth/auth_session.dart';

class AuthProvider extends ChangeNotifier {
  final AuthApiService _apiService;

  AuthProvider({required AuthApiService apiService}) : _apiService = apiService;

  AuthSession? _currentSession;
  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;
  Map<String, dynamic>? _fieldErrors;
  String? _pendingVerificationEmail;
  int _operationToken = 0;

  AuthSession? get currentSession => _currentSession;
  String? get accessToken => _currentSession?.accessToken;
  bool get isAuthenticated => _currentSession != null;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;
  Map<String, dynamic>? get fieldErrors => _fieldErrors;
  String? get pendingVerificationEmail => _pendingVerificationEmail;

  void clearMessages() {
    if (_errorMessage == null &&
        _successMessage == null &&
        _fieldErrors == null) {
      return;
    }
    _clearMessagesInternal();
    notifyListeners();
  }

  void setPendingVerificationEmail(String? email) {
    if (_pendingVerificationEmail == email) return;
    _pendingVerificationEmail = email;
    notifyListeners();
  }

  Future<bool> register({
    required String email,
    required String password,
    required bool termsAccepted,
  }) => _runAuthAction(
    () => _apiService.register(
      email: email,
      password: password,
      termsAccepted: termsAccepted,
    ),
    onSuccess: (msg) {
      _successMessage = msg;
      _pendingVerificationEmail = email;
    },
  );

  Future<bool> verifyEmail({
    required String email,
    required String code,
  }) => _runAuthAction(
    () => _apiService.verifyEmail(email: email, code: code),
    onSuccess: (msg) => _successMessage = msg,
  );

  Future<bool> login({
    required String email,
    required String password,
  }) => _runAuthAction(
    () => _apiService.login(email: email, password: password),
    onSuccess: (session) {
      _currentSession = session;
      _pendingVerificationEmail = null;
    },
    onApiError: (e) {
      if (e.statusCode == 403) {
        _pendingVerificationEmail = email;
      }
    },
  );

  void logout() {
    _operationToken++;
    _currentSession = null;
    _clearMessagesInternal();
    _pendingVerificationEmail = null;
    _isLoading = false;
    notifyListeners();
  }

  Future<bool> _runAuthAction<T>(
    Future<T> Function() request, {
    required void Function(T result) onSuccess,
    void Function(ApiException)? onApiError,
  }) async {
    if (_isLoading) return false;

    final token = ++_operationToken;
    _clearMessagesInternal();
    _isLoading = true;
    notifyListeners();

    try {
      final result = await request();
      if (token != _operationToken) return false;
      onSuccess(result);
      return true;
    } on ApiException catch (e) {
      if (token != _operationToken) return false;
      _errorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      onApiError?.call(e);
      return false;
    } catch (_) {
      if (token != _operationToken) return false;
      _errorMessage = 'Une erreur inattendue est survenue.';
      return false;
    } finally {
      if (token == _operationToken) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  void _clearMessagesInternal() {
    _errorMessage = null;
    _successMessage = null;
    _fieldErrors = null;
  }
}
