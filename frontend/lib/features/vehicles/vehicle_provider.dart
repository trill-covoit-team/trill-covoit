import 'package:flutter/foundation.dart';
import 'package:trill_covoit/core/network/api_exception.dart';
import 'package:trill_covoit/features/vehicles/vehicle.dart';
import 'package:trill_covoit/features/vehicles/vehicle_api_service.dart';

class VehicleProvider extends ChangeNotifier {
  final VehicleApiService _apiService;

  VehicleProvider({required VehicleApiService apiService})
    : _apiService = apiService;

  List<Vehicle> _vehicles = const [];
  bool _hasLoaded = false;
  bool _isLoading = false;
  String? _errorMessage;

  List<Vehicle> get vehicles => List.unmodifiable(_vehicles);
  bool get hasLoaded => _hasLoaded;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Charge (ou recharge) les véhicules actifs de l'utilisateur authentifié.
  Future<void> loadVehicles() async {
    if (_isLoading) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _vehicles = await _apiService.getMyVehicles();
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
