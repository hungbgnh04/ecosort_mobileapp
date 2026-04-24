import 'dart:async';

import 'package:flutter/material.dart';

import '../ml/garbage_classifier.dart';
import '../services/google_account_service.dart';
import '../services/points_service.dart';
import '../services/user_profile_service.dart';
import 'login_screen.dart';
import 'dart:ui';

/// Startup screen (in-app splash) – styled to match the provided mock.
/// - Center logo (rounded-corner tile)
/// - Title + tagline
/// - Thin animated progress bar
/// - Small footer note
class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key, required this.next});

  final Widget next;

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen>
    with SingleTickerProviderStateMixin {
  Object? _error;
  late final AnimationController _progressCtrl;

  @override
  void initState() {
    super.initState();

    _progressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    unawaited(_boot());
  }

  Future<void> _boot() async {
    late final bool isLoggedIn;
    try {
      // Restore Google sign-in state (no Drive scopes)
      // (GoogleAccountService.init() already attempts signInSilently).
      await GoogleAccountService.instance.init();

      // Load model once at startup (if your app already caches, this is cheap)
      await GarbageClassifier.instance.load();

      final profile = await UserProfileService.instance.getProfile();
      final googleUser = GoogleAccountService.instance.currentUser.value;
      if (!profile.isGoogleLinked && googleUser != null) {
        await UserProfileService.instance.setFromGoogle(
          displayName: googleUser.displayName ?? 'Người dùng',
          email: googleUser.email,
          photoUrl: googleUser.photoUrl,
        );
      }
      final refreshedProfile = await UserProfileService.instance.getProfile();
      isLoggedIn = refreshedProfile.isGoogleLinked;

      // Sync Firestore points to local cache when already logged in (e.g. app restart).
      if (isLoggedIn) {
        await PointsService.instance.syncFromFirestore();
      }
    } catch (e) {
      _error = e;
      isLoggedIn = false;
    }

    if (!mounted) return;
    // Hold a tiny moment so animation doesn't flash.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => isLoggedIn ? widget.next : const LoginScreen(),
      ),
    );
  }

  @override
  void dispose() {
    _progressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textColor = const Color(0xFF0D1B12);
    final subColor = const Color(0xFF6D5CA8);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SizedBox.expand(
          child: Column(
            children: [
              const SizedBox(height: 48),

              // Logo tile (rounded corners) – NO crop, just contain + padding.
              _LogoTile(
                assetPath: 'assets/images/logoECOMeSort1_trim.png',
                size: 160,
                radius: 32,
              ),

              const SizedBox(height: 22),

              // Title + tagline
              Text(
                'ECOMeSort',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: textColor,
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.6,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'SỐNG XANH MỖI NGÀY',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: subColor.withAlpha(179), // ~0.7
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 3.0,
                ),
              ),

              const Spacer(),

              // Bottom progress + footer
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 56),
                child: Column(
                  children: [
                    _ThinProgressBar(controller: _progressCtrl),
                    const SizedBox(height: 22),
                    Opacity(
                      opacity: 0.35,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.shield_outlined, size: 16),
                          SizedBox(width: 8),
                          Text(
                            'ĐANG TẢI',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 2.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        'Có lỗi khi khởi động: $_error',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.redAccent,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 28),
                  ],
                ),
              ),

              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogoTile extends StatelessWidget {
  const _LogoTile({
    required this.assetPath,
    required this.size,
    required this.radius,
  });

  final String assetPath;
  final double size;
  final double radius;

  @override
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.transparent, // ✅ bỏ nền trắng để không lộ viền
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            blurRadius: 22,
            offset: const Offset(0, 14),
            color: const Color(0xFF2D1676).withAlpha(31),
          ),
          BoxShadow(
            blurRadius: 10,
            offset: const Offset(0, 6),
            color: Colors.black.withAlpha(15),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // ✅ NỀN: cover để lấp đầy tile => không còn viền trắng
            Image.asset(
              assetPath,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.high,
            ),

            // (tuỳ chọn) phủ trắng nhẹ để nền dịu, nhìn sạch hơn
            Container(color: Colors.white.withAlpha(18)),

            // ✅ TRÊN: contain để giữ đủ chữ (không crop)
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius * 0.35),
                child: Image.asset(
                  assetPath,
                  fit: BoxFit.contain,
                  alignment: Alignment.center,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, __, ___) => const Center(
                    child: Text(
                      'ECOMeSort',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThinProgressBar extends StatelessWidget {
  const _ThinProgressBar({required this.controller});

  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 2,
        color: Colors.black.withAlpha(15), // ~0.06
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            // Create a "moving highlight" chunk rather than filling to 100%.
            final t = controller.value; // 0..1
            final chunkW = 0.28; // fraction width of the moving bar
            final left = (1.0 + chunkW) * t - chunkW; // -chunkW .. 1
            return Align(
              alignment: Alignment(left * 2 - 1, 0), // map 0..1 => -1..1
              child: FractionallySizedBox(
                widthFactor: chunkW,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        const Color(0xFF2D1676).withAlpha(13),  // ~0.05
                        const Color(0xFF2D1676).withAlpha(230), // ~0.9
                        const Color(0xFF2D1676).withAlpha(13),  // ~0.05
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
