import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

class GoogleSignInSetupException implements Exception {
  const GoogleSignInSetupException(this.cause);

  final Object cause;

  @override
  String toString() {
    return 'Google Sign-In chua khop cau hinh Firebase/OAuth. '
        'Hay them SHA-1/SHA-256 cua keystore dang build vao Firebase, '
        'tai lai google-services.json va cai lai app. Chi tiet: $cause';
  }
}

/// Google account linking for displayName/email/photoUrl.
class GoogleAccountService {
  GoogleAccountService._();
  static final GoogleAccountService instance = GoogleAccountService._();

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: const <String>[
      'email',
      'profile',
    ],
  );

  final ValueNotifier<GoogleSignInAccount?> currentUser =
      ValueNotifier<GoogleSignInAccount?>(null);

  Future<void> init() async {
    currentUser.value = _googleSignIn.currentUser;
    _googleSignIn.onCurrentUserChanged.listen((user) {
      currentUser.value = user;
    });

    try {
      await _googleSignIn.signInSilently();
    } catch (e) {
      if (kDebugMode) debugPrint('[EcoSort] Google silent sign-in ignored: $e');
    }
  }

  Future<GoogleSignInAccount?> signIn() async {
    try {
      final user = await _googleSignIn.signIn();
      currentUser.value = user;
      return user;
    } on PlatformException catch (e) {
      if (_isGoogleSignInConfigurationError(e)) {
        throw GoogleSignInSetupException(e);
      }
      rethrow;
    }
  }

  bool _isGoogleSignInConfigurationError(PlatformException e) {
    final details = [
      e.code,
      e.message,
      e.details?.toString(),
    ].whereType<String>().join(' ');

    return details.contains('sign_in_failed') ||
        details.contains('ApiException: 10') ||
        details.contains('ApiException: 12500') ||
        details.contains('DEVELOPER_ERROR');
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.disconnect();
    } catch (e) {
      if (kDebugMode) debugPrint('[EcoSort] Google signOut error: $e');
    }
    currentUser.value = null;
  }
}
