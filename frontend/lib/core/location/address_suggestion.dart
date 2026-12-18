class AddressSuggestion {
  final String label;
  final double lat;
  final double lng;
  final String? context;

  const AddressSuggestion({
    required this.label,
    required this.lat,
    required this.lng,
    this.context,
  });

  /// Parse une feature GeoJSON retournée par la Géoplateforme IGN (`data.geopf.fr`).
  ///
  /// GeoJSON fournit `geometry.coordinates` dans l'ordre
  /// `[longitude, latitude]`. On mappe explicitement `coordinates[1]` vers [lat]
  /// et `coordinates[0]` vers [lng].
  factory AddressSuggestion.fromGeoJsonFeature(Map<String, dynamic> feature) {
    final properties = feature['properties'];
    if (properties is! Map<String, dynamic>) {
      throw const FormatException('Champ "properties" manquant ou invalide.');
    }

    final label = _extractLabel(properties);
    if (label == null) {
      throw const FormatException('Champ "label" ou "toponym" manquant ou invalide.');
    }

    final geometry = feature['geometry'];
    if (geometry is! Map<String, dynamic>) {
      throw const FormatException('Champ "geometry" manquant ou invalide.');
    }

    final coordinates = geometry['coordinates'];
    if (coordinates is! List || coordinates.length < 2) {
      throw const FormatException('Champ "coordinates" manquant ou invalide.');
    }

    final lng = _parseCoordinate(coordinates[0], 'longitude', min: -180, max: 180);
    final lat = _parseCoordinate(coordinates[1], 'latitude', min: -90, max: 90);

    final context = _extractContext(properties);

    return AddressSuggestion(label: label, lat: lat, lng: lng, context: context);
  }

  static String? _extractLabel(Map<String, dynamic> properties) {
    final rawLabel = _firstNonEmptyString(properties['label']);
    if (rawLabel != null) {
      return rawLabel;
    }

    // Les résultats de l'index `poi` utilisent `toponym` (ou `name`) + `postcode` / `city`.
    final toponym =
        _firstNonEmptyString(properties['toponym']) ?? _firstNonEmptyString(properties['name']);
    if (toponym == null) {
      return null;
    }

    final postcode = _firstNonEmptyString(properties['postcode']);
    final city = _firstNonEmptyString(properties['city']);
    final localityParts = <String>[
      ?postcode,
      if (city != null && city.toLowerCase() != toponym.toLowerCase()) city,
    ];
    final locality = localityParts.join(' ');
    return locality.isEmpty ? toponym : '$toponym, $locality';
  }

  static String? _extractContext(Map<String, dynamic> properties) {
    final rawContext = _firstNonEmptyString(properties['context']);
    if (rawContext != null) {
      return rawContext;
    }

    final category = _firstNonEmptyString(properties['category']);
    if (category == null) {
      return null;
    }
    return '${category[0].toUpperCase()}${category.substring(1)}';
  }

  static String? _firstNonEmptyString(dynamic raw) {
    if (raw is String) {
      final trimmed = raw.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    if (raw is List) {
      for (final item in raw) {
        if (item is String && item.trim().isNotEmpty) {
          return item.trim();
        }
      }
    }
    return null;
  }

  static double _parseCoordinate(
    dynamic raw,
    String name, {
    required double min,
    required double max,
  }) {
    final value = raw is num
        ? raw.toDouble()
        : (raw != null ? double.tryParse(raw.toString()) : null);
    if (value == null || !value.isFinite || value < min || value > max) {
      throw FormatException('Coordonnée "$name" invalide.');
    }
    return value;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AddressSuggestion &&
          runtimeType == other.runtimeType &&
          label == other.label &&
          lat == other.lat &&
          lng == other.lng &&
          context == other.context;

  @override
  int get hashCode => Object.hash(label, lat, lng, context);

  @override
  String toString() => 'AddressSuggestion(label: $label, lat: $lat, lng: $lng, context: $context)';
}
