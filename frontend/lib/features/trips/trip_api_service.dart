import 'package:trill_covoit/core/network/api_client.dart';
import 'package:trill_covoit/core/network/api_exception.dart';
import 'package:trill_covoit/features/trips/trip.dart';

class TripApiService {
  final ApiClient _client;

  TripApiService({required ApiClient apiClient}) : _client = apiClient;

  /// Récupère la liste des trajets créés par l'utilisateur authentifié.
  Future<List<Trip>> getMyTrips() async {
    final data = await _client.get('/users/me/trips');
    if (data is! List) {
      throw const ApiException(message: 'Réponse invalide du serveur.');
    }

    return data.map(_parseTrip).toList();
  }

  /// Récupère le détail d'un trajet par son identifiant.
  Future<Trip> getTrip(int tripId) async {
    final data = await _client.get('/trips/$tripId');
    return _parseTrip(data);
  }

  /// Publie un nouveau trajet ponctuel (`POST /trips`).
  Future<Trip> createTrip({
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
    final data = await _client.post(
      '/trips',
      body: {
        'vehicleId': vehicleId,
        'departureAddress': departureAddress.trim(),
        'departureLat': departureLat,
        'departureLng': departureLng,
        'arrivalAddress': arrivalAddress.trim(),
        'arrivalLat': arrivalLat,
        'arrivalLng': arrivalLng,
        'departureDatetime': departureDatetime.toUtc().toIso8601String(),
        'offeredSeats': offeredSeats,
      },
    );
    return _parseTrip(data);
  }

  Trip _parseTrip(dynamic data) {
    if (data is! Map<String, dynamic>) {
      throw const ApiException(message: 'Réponse invalide du serveur.');
    }

    try {
      return Trip.fromJson(data);
    } on FormatException {
      throw const ApiException(message: 'Réponse invalide du serveur.');
    }
  }
}
