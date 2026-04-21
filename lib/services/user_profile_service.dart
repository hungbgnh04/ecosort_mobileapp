import 'package:shared_preferences/shared_preferences.dart';

class UserProfile {
  final String displayName;
  final String handle;
  final String? email;
  final String? photoUrl;
  final bool isGoogleLinked;

  const UserProfile({
    required this.displayName,
    required this.handle,
    this.email,
    this.photoUrl,
    this.isGoogleLinked = false,
  });
}

/// Local profile store so Home + Profile screens show the same user info.
///
/// Persisted via SharedPreferences.
class UserProfileService {
  UserProfileService._();
  static final UserProfileService instance = UserProfileService._();

  static const _kName = 'user.displayName';
  static const _kHandle = 'user.handle';
  static const _kEmail = 'user.email';
  static const _kPhotoUrl = 'user.photoUrl';
  static const _kGoogleLinked = 'user.googleLinked';

  Future<UserProfile> getProfile() async {
    final sp = await SharedPreferences.getInstance();
    final name = sp.getString(_kName) ?? 'Xuân Phúc';
    final handle = sp.getString(_kHandle) ?? 'ecosort_mobileapp';
    final email = sp.getString(_kEmail);
    final photoUrl = sp.getString(_kPhotoUrl);
    final linked = sp.getBool(_kGoogleLinked) ?? false;
    return UserProfile(
      displayName: name,
      handle: handle,
      email: email,
      photoUrl: photoUrl,
      isGoogleLinked: linked,
    );
  }

  Future<void> setDisplayName(String name) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kName, name);
  }

  Future<void> setHandle(String handle) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kHandle, handle);
  }

  /// Update local profile info after the user links a Google account.
  ///
  /// This keeps Home + Profile screens consistent.
  Future<void> setFromGoogle({
    required String displayName,
    required String email,
    String? photoUrl,
  }) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kName, displayName);
    // For handle we keep it short and stable.
    await sp.setString(_kHandle, email);
    await sp.setString(_kEmail, email);
    if (photoUrl != null) {
      await sp.setString(_kPhotoUrl, photoUrl);
    }
    await sp.setBool(_kGoogleLinked, true);
  }

  Future<void> clearGoogleLink() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(_kGoogleLinked, false);
    await sp.remove(_kEmail);
    await sp.remove(_kPhotoUrl);
  }
}
