import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Chỉ dùng để LIÊN KẾT tài khoản Google (lấy displayName/email/photoUrl).
///
/// Đã bỏ toàn bộ phần Google Drive API (upload/list folder) để:
/// - clean code
/// - giảm dependencies (không cần googleapis/http)
class GoogleAccountService {
  GoogleAccountService._();
  static final GoogleAccountService instance = GoogleAccountService._();

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: const <String>[
      'email',
      'profile',
    ],
  );

  final ValueNotifier<GoogleSignInAccount?> currentUser = ValueNotifier<GoogleSignInAccount?>(null);

  Future<void> init() async {
    currentUser.value = _googleSignIn.currentUser;
    _googleSignIn.onCurrentUserChanged.listen((user) {
      currentUser.value = user;
    });

    // Silent sign-in để UI hiển thị trạng thái đã liên kết (nếu có)
    try {
      await _googleSignIn.signInSilently();
    } catch (_) {
      // ignore
    }
  }

  Future<GoogleSignInAccount?> signIn() async {
    final user = await _googleSignIn.signIn();
    currentUser.value = user;
    return user;
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.disconnect();
    } catch (e) {
      // disconnect có thể throw nếu user chưa sign-in
      if (kDebugMode) debugPrint('[EcoSort] Google signOut error: $e');
    }
    currentUser.value = null;
  }
}
