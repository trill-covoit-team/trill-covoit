import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/core/network/api_exception.dart';
import 'package:trill_covoit/features/vehicles/vehicle.dart';

class VehicleApiService {
  final ApiClient _client;

  VehicleApiService({required ApiClient apiClient}) : _client = apiClient;

  /// Récupère la liste des véhicules actifs de l'utilisateur authentifié.
  Future<List<Vehicle>> getMyVehicles() async {
    final data = await _client.get('/users/me/vehicles');
    if (data is! List) {
      throw const ApiException(message: 'Réponse invalide du serveur.');
    }

    return data.map(_parseVehicle).toList();
  }

  /// Ajoute un nouveau véhicule pour l'utilisateur authentifié.
  Future<Vehicle> createVehicle({
    required String brand,
    required String model,
    required int passengerCapacity,
  }) async {
    final data = await _client.post(
      '/users/me/vehicles',
      body: {
        'brand': brand.trim(),
        'model': model.trim(),
        'passengerCapacity': passengerCapacity,
      },
    );
    return _parseVehicle(data);
  }

  Vehicle _parseVehicle(dynamic data) {
    if (data is! Map<String, dynamic>) {
      throw const ApiException(message: 'Réponse invalide du serveur.');
    }

    try {
      return Vehicle.fromJson(data);
    } on FormatException {
      throw const ApiException(message: 'Réponse invalide du serveur.');
    }
  }
}
