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

  bool _isSubmitting = false;
  String? _submitErrorMessage;
  Map<String, dynamic>? _fieldErrors;

  List<Vehicle> get vehicles => List.unmodifiable(_vehicles);
  bool get hasLoaded => _hasLoaded;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  bool get isSubmitting => _isSubmitting;
  String? get submitErrorMessage => _submitErrorMessage;
  Map<String, dynamic>? get fieldErrors => _fieldErrors;

  void clearSubmitError() {
    if (_submitErrorMessage == null && _fieldErrors == null) return;
    _submitErrorMessage = null;
    _fieldErrors = null;
    notifyListeners();
  }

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

  /// Ajoute un véhicule pour l'utilisateur authentifié. Retourne `true` en cas de succès.
  Future<bool> createVehicle({
    required String brand,
    required String model,
    required int passengerCapacity,
  }) => _runMutation(() async {
    final created = await _apiService.createVehicle(
      brand: brand,
      model: model,
      passengerCapacity: passengerCapacity,
    );
    _vehicles = [..._vehicles, created];
    _hasLoaded = true;
  });

  /// Met à jour un véhicule existant. Retourne `true` en cas de succès.
  Future<bool> updateVehicle({
    required int vehicleId,
    String? brand,
    String? model,
    int? passengerCapacity,
  }) => _runMutation(() async {
    final updated = await _apiService.updateVehicle(
      vehicleId: vehicleId,
      brand: brand,
      model: model,
      passengerCapacity: passengerCapacity,
    );
    _vehicles = _vehicles
        .map((v) => v.vehicleId == vehicleId ? updated : v)
        .toList();
  });

  /// Supprime un véhicule de l'utilisateur authentifié. Retourne `true` en cas de succès.
  Future<bool> deleteVehicle(int vehicleId) => _runMutation(() async {
    await _apiService.deleteVehicle(vehicleId);
    _vehicles = _vehicles.where((v) => v.vehicleId != vehicleId).toList();
  });

  Future<bool> _runMutation(Future<void> Function() action) async {
    if (_isSubmitting) return false;

    _isSubmitting = true;
    _submitErrorMessage = null;
    _fieldErrors = null;
    notifyListeners();

    try {
      await action();
      return true;
    } on ApiException catch (e) {
      _submitErrorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      return false;
    } catch (_) {
      _submitErrorMessage = 'Une erreur inattendue est survenue.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }
}
