import '../../../core/network/api_client.dart';
import '../models/profile.dart';

abstract class ProfileRepository {
  Future<UserProfile> getProfile();
  Future<UserRewards> getRewards();
}

class RemoteProfileRepository implements ProfileRepository {
  RemoteProfileRepository(this._api);

  final ApiClient _api;

  @override
  Future<UserProfile> getProfile() async {
    final json = await _api.getJson('/me/profile', expectedStatusCode: 200);
    return UserProfile.fromJson(json);
  }

  @override
  Future<UserRewards> getRewards() async {
    final json = await _api.getJson('/me/rewards', expectedStatusCode: 200);
    return UserRewards.fromJson(json);
  }
}
