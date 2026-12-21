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

  bool _isSubmitting = false;
  String? _submitErrorMessage;
  Map<String, dynamic>? _fieldErrors;

  List<Trip> _searchResults = const [];
  bool _hasSearched = false;
  bool _isSearching = false;
  String? _searchErrorMessage;
  Map<String, dynamic>? _searchFieldErrors;
  int _searchRequestId = 0;

  List<Trip> get myTrips => List.unmodifiable(_myTrips);
  bool get hasLoaded => _hasLoaded;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Trip? get selectedTrip => _selectedTrip;
  bool get isLoadingDetail => _isLoadingDetail;
  String? get detailErrorMessage => _detailErrorMessage;

  bool get isSubmitting => _isSubmitting;
  String? get submitErrorMessage => _submitErrorMessage;
  Map<String, dynamic>? get fieldErrors => _fieldErrors;

  List<Trip> get searchResults => List.unmodifiable(_searchResults);
  bool get hasSearched => _hasSearched;
  bool get isSearching => _isSearching;
  String? get searchErrorMessage => _searchErrorMessage;
  Map<String, dynamic>? get searchFieldErrors => _searchFieldErrors;

  void clearSubmitError() {
    if (_submitErrorMessage == null && _fieldErrors == null) return;
    _submitErrorMessage = null;
    _fieldErrors = null;
    notifyListeners();
  }

  void clearSearchError() {
    if (_searchErrorMessage == null && _searchFieldErrors == null) return;
    _searchErrorMessage = null;
    _searchFieldErrors = null;
    notifyListeners();
  }

  void resetSearch() {
    _searchRequestId++;
    _searchResults = const [];
    _hasSearched = false;
    _isSearching = false;
    _searchErrorMessage = null;
    _searchFieldErrors = null;
    notifyListeners();
  }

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

  /// Publie un nouveau trajet et met à jour `myTrips` trié par `departureDatetime DESC`.
  /// Retourne le [Trip] créé en cas de succès, ou `null` en cas d'erreur.
  Future<Trip?> createTrip({
    required int vehicleId,
    required String departureAddress,
    required double departureLat,
    required double departureLng,
    required String arrivalAddress,
    required double arrivalLat,
    required double arrivalLng,
    required DateTime departureDatetime,
    required int offeredSeats,
  }) async {
    if (_isSubmitting) return null;

    _isSubmitting = true;
    _submitErrorMessage = null;
    _fieldErrors = null;
    notifyListeners();

    try {
      final created = await _apiService.createTrip(
        vehicleId: vehicleId,
        departureAddress: departureAddress,
        departureLat: departureLat,
        departureLng: departureLng,
        arrivalAddress: arrivalAddress,
        arrivalLat: arrivalLat,
        arrivalLng: arrivalLng,
        departureDatetime: departureDatetime,
        offeredSeats: offeredSeats,
      );

      _selectedTrip = created;
      _myTrips = [
        created,
        ..._myTrips.where((item) => item.tripId != created.tripId),
      ]..sort((a, b) => b.departureDatetime.compareTo(a.departureDatetime));
      return created;
    } on ApiException catch (e) {
      _submitErrorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      return null;
    } catch (_) {
      _submitErrorMessage = 'Une erreur inattendue est survenue.';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Recherche les trajets disponibles correspondant aux critères fournis.
  Future<bool> searchTrips({
    required double departureLat,
    required double departureLng,
    required double arrivalLat,
    required double arrivalLng,
    required DateTime date,
    int? departureHour,
    int? departureMinute,
    int? timeMarginMinutes,
    double? radiusKm,
    double? maxPrice,
    int? minSeats,
  }) async {
    final requestId = ++_searchRequestId;
    _isSearching = true;
    _searchErrorMessage = null;
    _searchFieldErrors = null;
    notifyListeners();

    try {
      final results = await _apiService.searchTrips(
        departureLat: departureLat,
        departureLng: departureLng,
        arrivalLat: arrivalLat,
        arrivalLng: arrivalLng,
        date: date,
        departureHour: departureHour,
        departureMinute: departureMinute,
        timeMarginMinutes: timeMarginMinutes,
        radiusKm: radiusKm,
        maxPrice: maxPrice,
        minSeats: minSeats,
      );
      if (requestId != _searchRequestId) return false;

      _searchResults = results;
      _hasSearched = true;
      return true;
    } on ApiException catch (e) {
      if (requestId != _searchRequestId) return false;
      _searchErrorMessage = e.message;
      _searchFieldErrors = e.fieldErrors;
      return false;
    } catch (_) {
      if (requestId != _searchRequestId) return false;
      _searchErrorMessage = 'Une erreur inattendue est survenue.';
      return false;
    } finally {
      if (requestId == _searchRequestId) {
        _isSearching = false;
        notifyListeners();
      }
    }
  }
}
