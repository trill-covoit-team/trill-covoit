import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:trill_covoit/core/location/address_suggestion.dart';

class GeocodingException implements Exception {
  final String message;

  const GeocodingException(this.message);

  @override
  String toString() => 'GeocodingException: $message';
}

class GeocodingService {
  static const String defaultBaseUrl = 'https://data.geopf.fr/geocodage/search';
  static const String defaultIndex = 'address,poi';
  static const Duration defaultTimeout = Duration(seconds: 8);
  static const int defaultLimit = 5;
  static const double _addressTieBreaker = 0.05;

  static final RegExp _punctuationPattern = RegExp(r"[,.;:\-'’]+");
  static final RegExp _whitespacePattern = RegExp(r'\s+');

  final http.Client _client;
  final String _baseUrl;
  final Duration _timeout;

  GeocodingService({
    required http.Client client,
    String baseUrl = defaultBaseUrl,
    Duration timeout = defaultTimeout,
  }) : _client = client,
       _baseUrl = baseUrl,
       _timeout = timeout;

  /// Recherche des suggestions d'adresses et de lieux d'intérêt (`index=address,poi`)
  /// via la Géoplateforme IGN.
  ///
  /// Lance `autocomplete=1` (préfixes en cours de frappe) et `autocomplete=0`
  /// (noms de lieux multi-mots / sigles) en parallèle, puis fusionne et trie
  /// les résultats par score décroissant.
  Future<List<AddressSuggestion>> search(String query, {int limit = defaultLimit}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const [];
    }

    GeocodingException? firstError;
    var succeeded = 0;

    Future<List<_ScoredSuggestion>> fetch(bool autocomplete) async {
      try {
        final items = await _search(trimmed, autocomplete: autocomplete, limit: limit);
        succeeded++;
        return items;
      } on GeocodingException catch (e) {
        firstError ??= e;
        return const [];
      }
    }

    final responses = await Future.wait([fetch(true), fetch(false)]);
    if (succeeded == 0 && firstError != null) {
      throw firstError!;
    }

    return _mergeSuggestions([...responses[0], ...responses[1]], limit: limit);
  }

  Future<List<_ScoredSuggestion>> _search(
    String query, {
    required bool autocomplete,
    required int limit,
  }) async {
    final uri = Uri.parse(_baseUrl).replace(
      queryParameters: {
        'q': query,
        'limit': limit.toString(),
        'index': defaultIndex,
        'autocomplete': autocomplete ? '1' : '0',
      },
    );

    final http.Response response;
    try {
      response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_timeout);
    } on TimeoutException {
      throw const GeocodingException("Le délai d'attente de la recherche d'adresse a expiré.");
    } on http.ClientException {
      throw const GeocodingException(
        "Impossible de joindre le service d'adresses. Vérifiez votre connexion.",
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const GeocodingException("La recherche d'adresse est temporairement indisponible.");
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const GeocodingException("Réponse invalide du service d'adresses.");
    }

    if (decoded is! Map<String, dynamic>) {
      throw const GeocodingException("Réponse invalide du service d'adresses.");
    }

    final features = decoded['features'];
    if (features is! List) {
      return const [];
    }

    final suggestions = <_ScoredSuggestion>[];
    for (final item in features) {
      if (item is! Map<String, dynamic>) continue;
      try {
        final suggestion = AddressSuggestion.fromGeoJsonFeature(item);
        final properties = item['properties'] as Map<String, dynamic>;
        final rawScore = properties['score'];
        final score = rawScore is num && rawScore.isFinite ? rawScore.toDouble() : 0.0;
        suggestions.add(
          _ScoredSuggestion(
            suggestion: suggestion,
            score: score,
            isAddress: properties['_type'] == 'address',
          ),
        );
      } on FormatException {
        // Ignore les entrées GeoJSON incomplètes ou malformées.
      }
    }

    return suggestions;
  }

  List<AddressSuggestion> _mergeSuggestions(
    List<_ScoredSuggestion> candidates, {
    required int limit,
  }) {
    final byKey = <String, _ScoredSuggestion>{};

    for (final candidate in candidates) {
      final key = _normalizeLabel(candidate.suggestion.label);
      final existing = byKey[key];
      // À score proche (±0,05), on privilégie l'adresse BAN pour son contexte département/région.
      if (existing == null || candidate.dedupePriority > existing.dedupePriority) {
        byKey[key] = candidate;
      }
    }

    final deduped = byKey.values.toList()..sort((a, b) => b.score.compareTo(a.score));
    return deduped.take(limit).map((entry) => entry.suggestion).toList();
  }

  static String _normalizeLabel(String label) {
    return label
        .toLowerCase()
        .replaceAll(_punctuationPattern, ' ')
        .replaceAll(_whitespacePattern, ' ')
        .trim();
  }
}

class _ScoredSuggestion {
  final AddressSuggestion suggestion;
  final double score;
  final bool isAddress;

  const _ScoredSuggestion({required this.suggestion, required this.score, required this.isAddress});

  double get dedupePriority => score + (isAddress ? GeocodingService._addressTieBreaker : 0.0);
}
