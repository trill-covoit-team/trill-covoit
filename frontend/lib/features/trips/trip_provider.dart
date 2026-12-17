import 'package:flutter/foundation.dart';
import 'package:trill_covoit/core/network/api_exception.dart';
import 'package:trill_covoit/features/trips/trip.dart';
import 'package:trill_covoit/features/trips/trip_api_service.dart';

class TripProvider extends ChangeNotifier {
  final TripApiService _apiService;

  TripProvider({required TripApiService apiService}) : _apiService = apiService;

  List<Trip> _myTrips = const [];
  bool _hasLoaded = false;
  bool _isLoading = false;
  String? _errorMessage;

  List<Trip> get myTrips => List.unmodifiable(_myTrips);
  bool get hasLoaded => _hasLoaded;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Charge (ou recharge) les trajets de l'utilisateur authentifié.
  Future<void> loadMyTrips() async {
    if (_isLoading) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _myTrips = await _apiService.getMyTrips();
      _hasLoaded = true;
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
