import '../../catalog/models/catalog_json.dart';

class ProfileBadge {
  const ProfileBadge({
    required this.id,
    required this.name,
    required this.description,
    required this.xpThreshold,
    required this.awardedAt,
  });

  final String id;
  final String name;
  final String description;
  final int xpThreshold;
  final DateTime? awardedAt;

  bool get unlocked => awardedAt != null;

  factory ProfileBadge.fromJson(Map<String, dynamic> json) {
    final rawAwarded = json['awardedAt'];
    DateTime? awardedAt;
    if (rawAwarded != null) {
      awardedAt = DateTime.tryParse(catalogString(rawAwarded))?.toUtc();
      if (awardedAt == null) invalidCatalogResponse();
    }
    return ProfileBadge(
      id: catalogId(json['id']),
      name: catalogString(json['name']),
      description: catalogString(json['description']),
      xpThreshold: catalogInt(json['xpThreshold'], min: 1),
      awardedAt: awardedAt,
    );
  }
}

class UserProfile {
  UserProfile({
    required this.userId,
    required this.email,
    required this.displayName,
    required this.totalXp,
    required this.level,
    required List<ProfileBadge> badges,
  }) : badges = List.unmodifiable(badges);

  final String userId;
  final String email;
  final String displayName;
  final int totalXp;
  final int level;
  final List<ProfileBadge> badges;

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    userId: catalogId(json['userId']),
    email: catalogString(json['email']),
    displayName: catalogString(json['displayName']),
    totalXp: catalogInt(json['totalXp']),
    level: catalogInt(json['level'], min: 1),
    badges: catalogList(json['badges'])
        .map((v) => ProfileBadge.fromJson(catalogObject(v)))
        .toList(),
  );
}

class UserRewards {
  UserRewards({
    required this.totalXp,
    required this.level,
    required this.xpInCurrentLevel,
    required this.xpToNextLevel,
    required List<ProfileBadge> badges,
  }) : badges = List.unmodifiable(badges);

  final int totalXp;
  final int level;
  final int xpInCurrentLevel;
  final int xpToNextLevel;
  final List<ProfileBadge> badges;

  double get levelProgress => (xpInCurrentLevel / 100.0).clamp(0.0, 1.0);

  factory UserRewards.fromJson(Map<String, dynamic> json) => UserRewards(
    totalXp: catalogInt(json['totalXp']),
    level: catalogInt(json['level'], min: 1),
    xpInCurrentLevel: catalogInt(json['xpInCurrentLevel']),
    xpToNextLevel: catalogInt(json['xpToNextLevel'], min: 1),
    badges: catalogList(json['badges'])
        .map((v) => ProfileBadge.fromJson(catalogObject(v)))
        .toList(),
  );
}
