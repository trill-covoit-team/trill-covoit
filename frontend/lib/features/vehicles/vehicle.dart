class Vehicle {
  final int vehicleId;
  final String brand;
  final String model;
  final int passengerCapacity;

  const Vehicle({
    required this.vehicleId,
    required this.brand,
    required this.model,
    required this.passengerCapacity,
  });

  String get displayName => '$brand $model';

  factory Vehicle.fromJson(Map<String, dynamic> json) {
    final rawId = json['vehicleId'];
    final vehicleId = rawId is int
        ? rawId
        : (rawId != null ? int.tryParse(rawId.toString()) : null);
    if (vehicleId == null) {
      throw const FormatException('Champ "vehicleId" manquant ou invalide.');
    }

    final rawBrand = json['brand'];
    if (rawBrand is! String || rawBrand.trim().isEmpty) {
      throw const FormatException('Champ "brand" manquant ou invalide.');
    }

    final rawModel = json['model'];
    if (rawModel is! String || rawModel.trim().isEmpty) {
      throw const FormatException('Champ "model" manquant ou invalide.');
    }

    final rawCapacity = json['passengerCapacity'];
    final passengerCapacity = rawCapacity is int
        ? rawCapacity
        : (rawCapacity != null ? int.tryParse(rawCapacity.toString()) : null);
    if (passengerCapacity == null || passengerCapacity <= 0) {
      throw const FormatException(
        'Champ "passengerCapacity" manquant ou invalide.',
      );
    }

    return Vehicle(
      vehicleId: vehicleId,
      brand: rawBrand.trim(),
      model: rawModel.trim(),
      passengerCapacity: passengerCapacity,
    );
  }
}
