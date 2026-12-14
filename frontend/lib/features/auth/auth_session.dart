class AuthSession {
  final int userId;
  final String email;
  final bool emailVerified;
  final String accessToken;
  final String tokenType;
  final String refreshToken;

  const AuthSession({
    required this.userId,
    required this.email,
    required this.emailVerified,
    required this.accessToken,
    this.tokenType = 'Bearer',
    required this.refreshToken,
  });

  bool get isAuthenticated => accessToken.isNotEmpty;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final rawId = json['userId'];
    final userId = rawId is int
        ? rawId
        : (rawId != null ? int.tryParse(rawId.toString()) : null);
    if (userId == null) {
      throw const FormatException('Champ "userId" manquant ou invalide.');
    }

    final email = json['email'];
    if (email is! String || email.trim().isEmpty) {
      throw const FormatException('Champ "email" manquant ou invalide.');
    }

    final emailVerified = json['emailVerified'];
    if (emailVerified is! bool) {
      throw const FormatException(
        'Champ "emailVerified" manquant ou invalide.',
      );
    }

    final accessToken = json['accessToken'];
    if (accessToken is! String || accessToken.trim().isEmpty) {
      throw const FormatException('Champ "accessToken" manquant ou invalide.');
    }

    final rawTokenType = json['tokenType'];
    final tokenType = rawTokenType is String && rawTokenType.trim().isNotEmpty
        ? rawTokenType
        : 'Bearer';

    final refreshToken = json['refreshToken'];
    if (refreshToken is! String || refreshToken.trim().isEmpty) {
      throw const FormatException('Champ "refreshToken" manquant ou invalide.');
    }

    return AuthSession(
      userId: userId,
      email: email,
      emailVerified: emailVerified,
      accessToken: accessToken,
      tokenType: tokenType,
      refreshToken: refreshToken,
    );
  }
}
