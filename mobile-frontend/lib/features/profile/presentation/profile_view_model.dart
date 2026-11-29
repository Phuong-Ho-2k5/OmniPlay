import 'package:flutter/foundation.dart';

import '../../catalog/presentation/catalog_message.dart';
import '../data/profile_repository.dart';
import '../models/profile.dart';
import 'profile_state.dart';

class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel(this._repository);

  final ProfileRepository _repository;

  UserProfile? _profile;
  UserRewards? _rewards;
  bool _loading = false;
  String? _message;
  bool _disposed = false;
  int _sequence = 0;

  ProfileState get state => ProfileState(
    profile: _profile,
    rewards: _rewards,
    loading: _loading,
    message: _message,
  );

  Future<void> load() async {
    if (_disposed) return;
    final seq = ++_sequence;
    _loading = true;
    _message = null;
    _emit();

    try {
      final results = await Future.wait([
        _repository.getProfile(),
        _repository.getRewards(),
      ]);
      if (_disposed || seq != _sequence) return;
      _profile = results[0] as UserProfile;
      _rewards = results[1] as UserRewards;
      _message = null;
    } catch (error) {
      if (_disposed || seq != _sequence) return;
      _message = catalogErrorMessage(error);
    } finally {
      if (!_disposed && seq == _sequence) {
        _loading = false;
        _emit();
      }
    }
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sequence++;
    super.dispose();
  }
}
