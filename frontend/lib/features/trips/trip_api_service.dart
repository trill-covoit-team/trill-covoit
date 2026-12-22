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

  /// Recherche des trajets disponibles selon le départ, l'arrivée, la date et les filtres optionnels (`GET /trips`).
  Future<List<Trip>> searchTrips({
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
    final formattedDate =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';

    final queryParams = <String, String>{
      'departureLat': departureLat.toString(),
      'departureLng': departureLng.toString(),
      'arrivalLat': arrivalLat.toString(),
      'arrivalLng': arrivalLng.toString(),
      'date': formattedDate,
    };

    if (departureHour != null && departureMinute != null) {
      final hh = departureHour.toString().padLeft(2, '0');
      final mm = departureMinute.toString().padLeft(2, '0');
      queryParams['departureTime'] = '$hh:$mm';
      if (timeMarginMinutes != null) {
        queryParams['timeMarginMinutes'] = timeMarginMinutes.toString();
      }
    }

    if (radiusKm != null) {
      queryParams['radiusKm'] = radiusKm.toString();
    }
    if (maxPrice != null) {
      queryParams['maxPrice'] = maxPrice.toStringAsFixed(2);
    }
    if (minSeats != null) {
      queryParams['minSeats'] = minSeats.toString();
    }

    final path = Uri(path: '/trips', queryParameters: queryParams).toString();
    final data = await _client.get(path);
    if (data is! List) {
      throw const ApiException(message: 'Réponse invalide du serveur.');
    }

    return data.map(_parseTrip).toList();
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
