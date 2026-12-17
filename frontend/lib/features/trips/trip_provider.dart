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

  Trip? _selectedTrip;
  int? _loadingTripId;
  bool _isLoadingDetail = false;
  String? _detailErrorMessage;

  List<Trip> get myTrips => List.unmodifiable(_myTrips);
  bool get hasLoaded => _hasLoaded;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Trip? get selectedTrip => _selectedTrip;
  bool get isLoadingDetail => _isLoadingDetail;
  String? get detailErrorMessage => _detailErrorMessage;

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

  /// Charge (ou recharge) le détail d'un trajet par son identifiant.
  Future<void> loadTripDetail(int tripId) async {
    if (_isLoadingDetail && _loadingTripId == tripId) return;

    if (_selectedTrip?.tripId != tripId) {
      _selectedTrip = null;
    }

    _loadingTripId = tripId;
    _isLoadingDetail = true;
    _detailErrorMessage = null;
    notifyListeners();

    try {
      final trip = await _apiService.getTrip(tripId);
      if (_loadingTripId != tripId) return;

      _selectedTrip = trip;
      if (_myTrips.any((item) => item.tripId == tripId)) {
        _myTrips = _myTrips
            .map((item) => item.tripId == tripId ? trip : item)
            .toList();
      }
    } on ApiException catch (e) {
      if (_loadingTripId != tripId) return;
      _detailErrorMessage = e.message;
    } catch (_) {
      if (_loadingTripId != tripId) return;
      _detailErrorMessage = 'Une erreur inattendue est survenue.';
    } finally {
      if (_loadingTripId == tripId) {
        _isLoadingDetail = false;
        _loadingTripId = null;
        notifyListeners();
      }
    }
  }
}
