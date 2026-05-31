import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'google_account_service.dart';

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
    final name = sp.getString(_kName) ?? 'Khách';
    final handle = sp.getString(_kHandle) ?? 'guest';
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

    // Best-effort Firestore sync for user profile.
    try {
      final googleUser = GoogleAccountService.instance.currentUser.value;
      if (googleUser != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(googleUser.id)
            .set({
              'displayName': displayName,
              'email': email,
              'photoUrl': photoUrl,
              'updatedAt': FieldValue.serverTimestamp(),
              'createdAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      }
    } catch (_) {
      // ignore to keep local profile flow stable
    }
  }

  Future<void> clearGoogleLink() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(_kGoogleLinked, false);
    await sp.setString(_kName, 'Khách');
    await sp.setString(_kHandle, 'guest');
    await sp.remove(_kEmail);
    await sp.remove(_kPhotoUrl);
  }
}
