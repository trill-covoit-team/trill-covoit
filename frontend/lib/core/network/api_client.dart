import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:trill_covoit/core/constants/api_constants.dart';
import 'package:trill_covoit/core/network/api_exception.dart';

typedef TokenProvider = String? Function();

class ApiClient {
  final http.Client _client;
  final String baseUrl;
  final TokenProvider? _tokenProvider;

  ApiClient({
    required http.Client client,
    required this.baseUrl,
    TokenProvider? tokenProvider,
  }) : _client = client,
       _tokenProvider = tokenProvider;

  /// Exécute une requête GET et retourne le corps JSON décodé (Map, List ou null si 204/vide).
  Future<dynamic> get(
    String path, {
    Map<String, String>? headers,
    bool authenticated = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final combinedHeaders = _buildHeaders(
      headers: headers,
      authenticated: authenticated,
    );

    final response = await _sendRequest(
      () => _client.get(uri, headers: combinedHeaders),
    );

    return _handleResponse(response);
  }

  /// Exécute une requête POST en sérialisant le corps en JSON.
  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
    bool authenticated = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final combinedHeaders = _buildHeaders(
      headers: headers,
      includeJsonContentType: true,
      authenticated: authenticated,
    );
    final encodedBody = body != null ? jsonEncode(body) : null;

    final response = await _sendRequest(
      () => _client.post(uri, headers: combinedHeaders, body: encodedBody),
    );

    return _handleResponse(response);
  }

  /// Exécute une requête PATCH en sérialisant le corps en JSON.
  Future<dynamic> patch(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
    bool authenticated = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final combinedHeaders = _buildHeaders(
      headers: headers,
      includeJsonContentType: true,
      authenticated: authenticated,
    );
    final encodedBody = body != null ? jsonEncode(body) : null;

    final response = await _sendRequest(
      () => _client.patch(uri, headers: combinedHeaders, body: encodedBody),
    );

    return _handleResponse(response);
  }

  /// Exécute une requête DELETE (attend une réponse 204 No Content).
  Future<void> delete(
    String path, {
    Map<String, String>? headers,
    bool authenticated = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final combinedHeaders = _buildHeaders(
      headers: headers,
      authenticated: authenticated,
    );

    final response = await _sendRequest(
      () => _client.delete(uri, headers: combinedHeaders),
    );

    _handleResponse(response);
  }

  /// Exécute une requête PUT multipart/form-data pour envoyer un fichier.
  Future<dynamic> putMultipart(
    String path, {
    required String fieldName,
    required List<int> bytes,
    required String filename,
    Map<String, String>? headers,
    bool authenticated = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final request = http.MultipartRequest('PUT', uri)
      ..headers.addAll(
        _buildHeaders(headers: headers, authenticated: authenticated),
      )
      ..files.add(
        http.MultipartFile.fromBytes(fieldName, bytes, filename: filename),
      );

    final response = await _sendRequest(() async {
      final streamedResponse = await _client.send(request);
      return http.Response.fromStream(streamedResponse);
    });

    return _handleResponse(response);
  }

  Map<String, String> _buildHeaders({
    Map<String, String>? headers,
    bool includeJsonContentType = false,
    bool authenticated = true,
  }) {
    final token = authenticated ? _tokenProvider?.call()?.trim() : null;
    return {
      'Accept': 'application/json',
      if (includeJsonContentType) 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      ...?headers,
    };
  }

  Future<http.Response> _sendRequest(
    Future<http.Response> Function() request,
  ) async {
    try {
      return await request().timeout(ApiConstants.requestTimeout);
    } on TimeoutException {
      throw const ApiException(
        message: "Le délai d'attente du serveur a expiré. Veuillez réessayer.",
      );
    } on http.ClientException {
      throw const ApiException(
        message: 'Impossible de joindre le serveur. Vérifiez votre connexion.',
      );
    }
  }

  dynamic _handleResponse(http.Response response) {
    final statusCode = response.statusCode;
    final hasBody = response.body.trim().isNotEmpty;

    if (statusCode >= 200 && statusCode < 300) {
      if (statusCode == 204 || !hasBody) {
        return null;
      }
      try {
        return jsonDecode(response.body);
      } on FormatException {
        throw ApiException(
          message: 'Réponse invalide du serveur.',
          statusCode: statusCode,
        );
      }
    }

    final defaultMessage = 'Une erreur est survenue ($statusCode)';
    if (!hasBody) {
      throw ApiException(message: defaultMessage, statusCode: statusCode);
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw ApiException(message: defaultMessage, statusCode: statusCode);
    }

    if (decoded is! Map<String, dynamic>) {
      throw ApiException(message: defaultMessage, statusCode: statusCode);
    }

    final rawMessage = decoded['message'];
    final message = (rawMessage is String && rawMessage.trim().isNotEmpty)
        ? rawMessage
        : defaultMessage;
    final code = decoded['code'] is String ? decoded['code'] as String : null;
    final fieldErrors = decoded['fieldErrors'] is Map<String, dynamic>
        ? decoded['fieldErrors'] as Map<String, dynamic>
        : null;

    throw ApiException(
      message: message,
      statusCode: statusCode,
      errorCode: code,
      fieldErrors: fieldErrors,
    );
  }
}
