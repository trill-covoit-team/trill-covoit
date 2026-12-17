import 'package:trill_covoit/features/user/public_user.dart';
import 'package:trill_covoit/features/vehicles/vehicle.dart';

enum TripStatus {
  published,
  cancelled,
  completed;

  String get label => switch (this) {
    TripStatus.published => 'Publié',
    TripStatus.cancelled => 'Annulé',
    TripStatus.completed => 'Terminé',
  };

  static TripStatus fromJson(dynamic value) {
    if (value is! String) {
      throw const FormatException('Champ "status" manquant ou invalide.');
    }

    return switch (value.trim().toUpperCase()) {
      'PUBLISHED' => TripStatus.published,
      'CANCELLED' => TripStatus.cancelled,
      'COMPLETED' => TripStatus.completed,
      _ => throw FormatException('Statut de trajet inconnu : "$value".'),
    };
  }
}

class Trip {
  final int tripId;
  final String departureAddress;
  final double departureLat;
  final double departureLng;
  final String arrivalAddress;
  final double arrivalLat;
  final double arrivalLng;
  final DateTime departureDatetime;
  final int offeredSeats;
  final int availableSeats;
  final double distanceKm;
  final int durationMinutes;
  final double estimatedTotalCost;
  final double pricePerSeat;
  final String pricingRule;
  final TripStatus status;
  final PublicUser driver;
  final Vehicle vehicle;

  const Trip({
    required this.tripId,
    required this.departureAddress,
    required this.departureLat,
    required this.departureLng,
    required this.arrivalAddress,
    required this.arrivalLat,
    required this.arrivalLng,
    required this.departureDatetime,
    required this.offeredSeats,
    required this.availableSeats,
    required this.distanceKm,
    required this.durationMinutes,
    required this.estimatedTotalCost,
    required this.pricePerSeat,
    required this.pricingRule,
    required this.status,
    required this.driver,
    required this.vehicle,
  });

  factory Trip.fromJson(Map<String, dynamic> json) {
    final rawDriver = json['driver'];
    if (rawDriver is! Map<String, dynamic>) {
      throw const FormatException('Champ "driver" manquant ou invalide.');
    }

    final rawVehicle = json['vehicle'];
    if (rawVehicle is! Map<String, dynamic>) {
      throw const FormatException('Champ "vehicle" manquant ou invalide.');
    }

    final offeredSeats = _parseInt(json['offeredSeats'], 'offeredSeats');
    if (offeredSeats <= 0) {
      throw const FormatException('Champ "offeredSeats" invalide.');
    }

    final availableSeats = _parseInt(json['availableSeats'], 'availableSeats');
    if (availableSeats < 0) {
      throw const FormatException('Champ "availableSeats" invalide.');
    }

    final durationMinutes = _parseInt(
      json['durationMinutes'],
      'durationMinutes',
    );
    if (durationMinutes < 0) {
      throw const FormatException('Champ "durationMinutes" invalide.');
    }

    return Trip(
      tripId: _parseInt(json['tripId'], 'tripId'),
      departureAddress: _parseRequiredString(
        json['departureAddress'],
        'departureAddress',
      ),
      departureLat: _parseDouble(json['departureLat'], 'departureLat'),
      departureLng: _parseDouble(json['departureLng'], 'departureLng'),
      arrivalAddress: _parseRequiredString(
        json['arrivalAddress'],
        'arrivalAddress',
      ),
      arrivalLat: _parseDouble(json['arrivalLat'], 'arrivalLat'),
      arrivalLng: _parseDouble(json['arrivalLng'], 'arrivalLng'),
      departureDatetime: _parseDateTime(
        json['departureDatetime'],
        'departureDatetime',
      ),
      offeredSeats: offeredSeats,
      availableSeats: availableSeats,
      distanceKm: _parseDouble(json['distanceKm'], 'distanceKm'),
      durationMinutes: durationMinutes,
      estimatedTotalCost: _parseDouble(
        json['estimatedTotalCost'],
        'estimatedTotalCost',
      ),
      pricePerSeat: _parseDouble(json['pricePerSeat'], 'pricePerSeat'),
      pricingRule: _parseRequiredString(json['pricingRule'], 'pricingRule'),
      status: TripStatus.fromJson(json['status']),
      driver: PublicUser.fromJson(rawDriver),
      vehicle: Vehicle.fromJson(rawVehicle),
    );
  }

  static int _parseInt(dynamic raw, String field) {
    final value = raw is int
        ? raw
        : (raw != null ? int.tryParse(raw.toString()) : null);
    if (value == null) {
      throw FormatException('Champ "$field" manquant ou invalide.');
    }
    return value;
  }

  static double _parseDouble(dynamic raw, String field) {
    final value = raw is num
        ? raw.toDouble()
        : (raw != null ? double.tryParse(raw.toString()) : null);
    if (value == null || !value.isFinite) {
      throw FormatException('Champ "$field" manquant ou invalide.');
    }
    return value;
  }

  static String _parseRequiredString(dynamic raw, String field) {
    if (raw is! String || raw.trim().isEmpty) {
      throw FormatException('Champ "$field" manquant ou invalide.');
    }
    return raw.trim();
  }

  static DateTime _parseDateTime(dynamic raw, String field) {
    final value = raw is String ? DateTime.tryParse(raw) : null;
    if (value == null) {
      throw FormatException('Champ "$field" manquant ou invalide.');
    }
    return value;
  }
}
