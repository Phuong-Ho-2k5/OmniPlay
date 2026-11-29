import '../models/profile.dart';

class ProfileState {
  const ProfileState({
    this.profile,
    this.rewards,
    required this.loading,
    this.message,
  });

  final UserProfile? profile;
  final UserRewards? rewards;
  final bool loading;
  final String? message;
}
