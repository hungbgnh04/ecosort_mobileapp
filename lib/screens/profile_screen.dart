import 'package:flutter/material.dart';

import '../services/points_service.dart';
import '../services/google_account_service.dart';
import '../services/user_profile_service.dart';
import 'points_history_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _points = 0;
  int _streak = 0;
  List<PointsEvent> _history = const [];
  bool _loading = true;
  bool _googleActionLoading = false;
  UserProfile _profile = const UserProfile(
    displayName: 'Khách',
    handle: 'guest',
  );

  Future<void>? _loadFuture;

  Future<void> _load() {
    final existing = _loadFuture;
    if (existing != null) return existing;
    final future = _loadInternal();
    _loadFuture = future;
    future.whenComplete(() {
      if (identical(_loadFuture, future)) {
        _loadFuture = null;
      }
    });
    return future;
  }

  Future<void> _loadInternal() async {
    setState(() => _loading = true);
    final profile = await UserProfileService.instance.getProfile();
    final total = await PointsService.instance.getTotal();
    final streak = await PointsService.instance.getStreak();
    final hist = await PointsService.instance.getHistory(limit: 20);
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _points = total;
      _streak = streak;
      _history = hist;
      _loading = false;
    });
  }

  Future<void> _linkGoogle() async {
    if (_googleActionLoading) return;
    setState(() => _googleActionLoading = true);
    try {
      final user = await GoogleAccountService.instance.signIn();
      if (user == null) return;
      await UserProfileService.instance.setFromGoogle(
        displayName: user.displayName ?? 'Người dùng',
        email: user.email,
        photoUrl: user.photoUrl,
      );
      await PointsService.instance.syncFromFirestore();
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã liên kết Google thành công.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Không thể liên kết Google: $e')));
    } finally {
      if (mounted) setState(() => _googleActionLoading = false);
    }
  }

  Future<void> _logoutGoogle() async {
    if (_googleActionLoading) return;
    setState(() => _googleActionLoading = true);
    try {
      await GoogleAccountService.instance.signOut();
      await PointsService.instance.clearForSignedOut();
      await UserProfileService.instance.clearGoogleLink();
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã đăng xuất. Bạn đang dùng app ở chế độ khách.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Không thể đăng xuất Google: $e')));
    } finally {
      if (mounted) setState(() => _googleActionLoading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF2D1676);
    const cardBg = Color(0xFFF2EFFA);
    final email = _profile.email?.trim();
    final hasEmail = email != null && email.isNotEmpty;
    final showHandle =
        _profile.handle.trim().isNotEmpty &&
        (!hasEmail ||
            _profile.handle.trim().toLowerCase() != email.toLowerCase());

    if (!_loading && !_profile.isGoogleLinked) {
      return Scaffold(
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
              children: [
                _GuestAccountLock(
                  loading: _googleActionLoading,
                  onLogin: _linkGoogle,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
            children: [
              // Top bar (match Home feel)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Xin chào, ${_profile.displayName}!',
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  // Settings/Debug screen removed to keep the app clean for release.
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Thông tin cá nhân',
                style: TextStyle(
                  fontSize: 18,
                  color: Color(0xFF2D1676),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 18),

              // Profile header card (same language as Home header)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: green, width: 3),
                        image: DecorationImage(
                          image:
                              (_profile.photoUrl != null &&
                                  _profile.photoUrl!.isNotEmpty)
                              ? NetworkImage(_profile.photoUrl!)
                              : const AssetImage('assets/images/avatar.webp')
                                    as ImageProvider,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _profile.displayName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (showHandle) ...[
                            const SizedBox(height: 2),
                            Text(
                              _profile.handle,
                              style: const TextStyle(
                                color: Colors.black54,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          if (hasEmail) ...[
                            const SizedBox(height: 2),
                            Text(
                              email,
                              style: const TextStyle(
                                color: Colors.black54,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Text(
                            _loading
                                ? 'Đang tải điểm xanh…'
                                : 'Điểm xanh: $_points',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 36,
                            child: OutlinedButton.icon(
                              onPressed: _googleActionLoading
                                  ? null
                                  : (_profile.isGoogleLinked
                                        ? _logoutGoogle
                                        : _linkGoogle),
                              icon: Icon(
                                _profile.isGoogleLinked
                                    ? Icons.logout_rounded
                                    : Icons.login_rounded,
                                size: 18,
                              ),
                              label: Text(
                                _googleActionLoading
                                    ? 'Đang xử lý...'
                                    : (_profile.isGoogleLinked
                                          ? 'Đăng xuất Google'
                                          : 'Đăng nhập Google'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Stats (same style as Home cards)
              Row(
                children: [
                  Expanded(
                    child: _HomeStyleStatCard(
                      bg: cardBg,
                      icon: Icons.local_fire_department_outlined,
                      title: 'Chuỗi ngày',
                      value: _loading ? '…' : '$_streak ngày',
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _HomeStyleStatCard(
                      bg: cardBg,
                      icon: Icons.eco_outlined,
                      title: 'Điểm xanh',
                      value: _loading ? '…' : '$_points điểm',
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Lịch sử điểm',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PointsHistoryScreen(),
                      ),
                    ),
                    child: const Text('Xem tất cả'),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(18),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_history.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Text(
                    'Chưa có lịch sử.\nHãy bấm “Xử lý” ở màn kết quả để hoàn thành các bước và nhận điểm.',
                    style: TextStyle(height: 1.35, color: Colors.black87),
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      for (int i = 0; i < _history.length; i++) ...[
                        _HistoryRowLight(e: _history[i]),
                        if (i != _history.length - 1)
                          Divider(
                            height: 1,
                            color: Colors.black.withValues(alpha: 0.08),
                          ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuestAccountLock extends StatelessWidget {
  final bool loading;
  final VoidCallback onLogin;

  const _GuestAccountLock({required this.loading, required this.onLogin});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF2D1676);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF2EFFA),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE7E1F4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: green.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.lock_person_rounded, color: green),
          ),
          const SizedBox(height: 14),
          const Text(
            'Hồ sơ cần đăng nhập',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          const Text(
            'Bạn vẫn có thể quét rác, xem hướng dẫn và bản đồ ở chế độ khách. Đăng nhập Google để đồng bộ hồ sơ, huy hiệu, nhiệm vụ, bảng xếp hạng và dữ liệu điểm thưởng.',
            style: TextStyle(
              color: Color(0xFF4B5563),
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: loading ? null : onLogin,
              icon: const Icon(Icons.login_rounded),
              label: Text(loading ? 'Đang đăng nhập...' : 'Đăng nhập Google'),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeStyleStatCard extends StatelessWidget {
  final Color bg;
  final IconData icon;
  final String title;
  final String value;
  const _HomeStyleStatCard({
    required this.bg,
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: Colors.black87),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

class _HistoryRowLight extends StatelessWidget {
  final PointsEvent e;
  const _HistoryRowLight({required this.e});

  @override
  Widget build(BuildContext context) {
    final dt = e.at.toLocal();
    final when =
        '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    // PointsEvent uses `title` and `points`.
    final sign = e.points >= 0 ? '+' : '';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.title,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 2),
                Text(
                  when,
                  style: const TextStyle(
                    color: Colors.black54,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: const Color(0xFF2D1676).withValues(alpha: 0.18),
            ),
            child: Text(
              '$sign${e.points}',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}
