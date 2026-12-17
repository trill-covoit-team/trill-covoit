class PublicUser {
  final int userId;
  final String? firstName;
  final String? lastName;
  final String? photoUrl;
  final String? bio;
  final DateTime createdAt;

  const PublicUser({
    required this.userId,
    this.firstName,
    this.lastName,
    this.photoUrl,
    this.bio,
    required this.createdAt,
  });

  String get displayName {
    final parts = [
      firstName?.trim(),
      lastName?.trim(),
    ].where((part) => part != null && part.isNotEmpty).cast<String>().toList();

    return parts.isNotEmpty ? parts.join(' ') : 'Utilisateur';
  }

  String get initials {
    final first = firstName?.trim();
    final last = lastName?.trim();
    if (first != null && first.isNotEmpty) {
      final lastInitial = (last != null && last.isNotEmpty) ? last[0] : '';
      return '${first[0]}$lastInitial'.toUpperCase();
    }
    if (last != null && last.isNotEmpty) {
      return last[0].toUpperCase();
    }
    return '?';
  }

  factory PublicUser.fromJson(Map<String, dynamic> json) {
    final rawId = json['userId'];
    final userId = rawId is int
        ? rawId
        : (rawId != null ? int.tryParse(rawId.toString()) : null);
    if (userId == null) {
      throw const FormatException('Champ "userId" manquant ou invalide.');
    }

    final rawCreatedAt = json['createdAt'];
    final createdAt = rawCreatedAt is String
        ? DateTime.tryParse(rawCreatedAt)
        : null;
    if (createdAt == null) {
      throw const FormatException('Champ "createdAt" manquant ou invalide.');
    }

    return PublicUser(
      userId: userId,
      firstName: json['firstName'] as String?,
      lastName: json['lastName'] as String?,
      photoUrl: json['photoUrl'] as String?,
      bio: json['bio'] as String?,
      createdAt: createdAt,
    );
  }
}
