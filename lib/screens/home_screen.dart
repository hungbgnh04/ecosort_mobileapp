import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../services/points_service.dart';
import '../services/user_profile_service.dart';
import 'profile_screen.dart';
import 'scan_camera_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _points = 0;
  int _streak = 0;
  String _name = 'Bạn';
  String? _photoUrl;
  List<PointsEvent> _history = const [];
  bool _loading = true;
  Future<void>? _loadFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() {
    final existing = _loadFuture;
    if (existing != null) return existing;
    final future = _loadInternal();
    _loadFuture = future;
    future.whenComplete(() {
      if (identical(_loadFuture, future)) _loadFuture = null;
    });
    return future;
  }

  Future<void> _loadInternal() async {
    try {
      final profile = await UserProfileService.instance.getProfile();
      final points = await PointsService.instance.getTotal();
      final streak = await PointsService.instance.getStreak();
      final history = await PointsService.instance.getHistory(limit: 10);
      if (!mounted) return;
      setState(() {
        _name = profile.displayName;
        _photoUrl = profile.photoUrl;
        _points = points;
        _streak = streak;
        _history = history;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _scan() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ScanCameraScreen()),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            _Header(name: _name, photoUrl: _photoUrl),
            const SizedBox(height: 18),
            _PointsHero(loading: _loading, points: _points, streak: _streak),
            const SizedBox(height: 24),
            Center(child: _ScanAction(onTap: _scan)),
            const SizedBox(height: 12),
            const Text(
              'Bắt đầu phân loại rác thải ngay\nđể nhận điểm thưởng.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: EcoTheme.muted,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 28),
            _SectionHeader(
              title: 'Lịch sử gần đây',
              onSeeAll: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              ),
            ),
            const SizedBox(height: 10),
            if (_loading)
              const _InfoCard(text: 'Đang tải lịch sử...')
            else if (_history.isEmpty)
              const _InfoCard(
                text:
                    'Chưa có hoạt động nào. Hãy quét món rác đầu tiên của bạn.',
              )
            else
              for (final event in _history.take(3)) ...[
                _HistoryTile(event: event),
                const SizedBox(height: 10),
              ],
            const SizedBox(height: 12),
            const Text(
              'Gợi ý hành động xanh',
              style: TextStyle(
                color: EcoTheme.ink,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            const _TipCard(),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String name;
  final String? photoUrl;

  const _Header({required this.name, required this.photoUrl});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: EcoTheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: EcoTheme.outlineVariant),
          ),
          child: Image.asset('assets/images/logoECOMeSort1.png'),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ECOMeSort',
                style: TextStyle(
                  color: EcoTheme.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Xin chào, $name!',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: EcoTheme.ink,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        CircleAvatar(
          radius: 21,
          backgroundColor: EcoTheme.surfaceLow,
          foregroundImage: photoUrl != null && photoUrl!.isNotEmpty
              ? NetworkImage(photoUrl!)
              : const AssetImage('assets/images/avatar.webp') as ImageProvider,
        ),
      ],
    );
  }
}

class _PointsHero extends StatelessWidget {
  final bool loading;
  final int points;
  final int streak;

  const _PointsHero({
    required this.loading,
    required this.points,
    required this.streak,
  });

  @override
  Widget build(BuildContext context) {
    final rank = _rank(points);
    final next = _nextRank(points);
    final progress = next.$2 == 0 ? 1.0 : (points / next.$2).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [EcoTheme.primaryContainer, EcoTheme.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ĐIỂM SINH THÁI HIỆN TẠI',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            loading ? '...' : '$points',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 42,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            loading ? 'Đang tải hạng...' : '$rank • $streak ngày liên tiếp',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: loading ? 0 : progress,
              minHeight: 7,
              backgroundColor: Colors.white24,
              color: EcoTheme.secondary,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            loading
                ? 'Đang đồng bộ điểm...'
                : next.$2 == 0
                ? 'Bạn đã đạt hạng cao nhất'
                : 'Còn ${next.$2 - points} điểm để lên ${next.$1}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }

  static String _rank(int points) {
    if (points >= 1000) return 'Eco Master';
    if (points >= 500) return 'Eco Hero';
    if (points >= 200) return 'Green Builder';
    if (points >= 50) return 'Eco Learner';
    return 'Green Starter';
  }

  static (String, int) _nextRank(int points) {
    if (points < 50) return ('Eco Learner', 50);
    if (points < 200) return ('Green Builder', 200);
    if (points < 500) return ('Eco Hero', 500);
    if (points < 1000) return ('Eco Master', 1000);
    return ('Eco Master', 0);
  }
}

class _ScanAction extends StatelessWidget {
  final VoidCallback onTap;

  const _ScanAction({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Ink(
        width: 164,
        height: 164,
        decoration: const BoxDecoration(
          color: EcoTheme.primary,
          shape: BoxShape.circle,
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.document_scanner_rounded, color: Colors.white, size: 52),
            SizedBox(height: 8),
            Text(
              'QUÉT RÁC',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback onSeeAll;

  const _SectionHeader({required this.title, required this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: EcoTheme.ink,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        TextButton(onPressed: onSeeAll, child: const Text('Xem tất cả')),
      ],
    );
  }
}

class _HistoryTile extends StatelessWidget {
  final PointsEvent event;

  const _HistoryTile({required this.event});

  @override
  Widget build(BuildContext context) {
    final positive = event.points >= 0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EcoTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: EcoTheme.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: EcoTheme.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              positive ? Icons.eco_rounded : Icons.redeem_rounded,
              color: EcoTheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  _date(event.at),
                  style: const TextStyle(color: EcoTheme.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            '${positive ? '+' : ''}${event.points}',
            style: TextStyle(
              color: positive ? EcoTheme.success : Colors.redAccent,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  static String _date(DateTime value) {
    final local = value.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month • $hour:$minute';
  }
}

class _InfoCard extends StatelessWidget {
  final String text;

  const _InfoCard({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: EcoTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: EcoTheme.outlineVariant),
      ),
      child: Text(text, style: const TextStyle(color: EcoTheme.muted)),
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: EcoTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: EcoTheme.outlineVariant),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lightbulb_outline_rounded, color: EcoTheme.secondary),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Làm sạch chai, lon và hộp trước khi đưa tới điểm thu gom để tăng khả năng tái chế.',
              style: TextStyle(color: EcoTheme.muted, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}
