class UserProfile {
  final int userId;
  final String email;
  final String? firstName;
  final String? lastName;
  final String? photoUrl;
  final String? bio;
  final DateTime createdAt;

  const UserProfile({
    required this.userId,
    required this.email,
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

    return parts.isNotEmpty ? parts.join(' ') : email;
  }

  UserProfile withoutPhoto() => UserProfile(
    userId: userId,
    email: email,
    firstName: firstName,
    lastName: lastName,
    photoUrl: null,
    bio: bio,
    createdAt: createdAt,
  );

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final rawId = json['userId'];
    final userId = rawId is int
        ? rawId
        : (rawId != null ? int.tryParse(rawId.toString()) : null);
    if (userId == null) {
      throw const FormatException('Champ "userId" manquant ou invalide.');
    }

    final rawEmail = json['email'];
    if (rawEmail is! String || rawEmail.trim().isEmpty) {
      throw const FormatException('Champ "email" manquant ou invalide.');
    }

    final rawCreatedAt = json['createdAt'];
    final createdAt = rawCreatedAt is String
        ? DateTime.tryParse(rawCreatedAt)
        : null;
    if (createdAt == null) {
      throw const FormatException('Champ "createdAt" manquant ou invalide.');
    }

    return UserProfile(
      userId: userId,
      email: rawEmail,
      firstName: json['firstName'] as String?,
      lastName: json['lastName'] as String?,
      photoUrl: json['photoUrl'] as String?,
      bio: json['bio'] as String?,
      createdAt: createdAt,
    );
  }
}
