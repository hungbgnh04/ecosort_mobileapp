import 'package:flutter/material.dart';

import '../data/waste_guides.dart';
import '../services/points_service.dart';
import '../services/user_profile_service.dart';
import 'map_screen.dart';
import 'profile_screen.dart';
import 'rewards_screen.dart';
import 'scan_camera_screen.dart';
import 'waste_result_screen.dart';

/// HomeScreen v2 – bám theo thiết kế mock (points + rank + CTA tròn + quick actions + lịch sử).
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = await UserProfileService.instance.getProfile();
    final pts = await PointsService.instance.getTotal();
    final streak = await PointsService.instance.getStreak();
    final hist = await PointsService.instance.getHistory(limit: 10);
    if (!mounted) return;
    setState(() {
      _name = profile.displayName;
      _photoUrl = profile.photoUrl;
      _points = pts;
      _streak = streak;
      _history = hist;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Keep the same fresh green accent as Camera screen.
    // (Used by scan frame + shutter ring in ScanCameraScreen)
    final primary = const Color(0xFF19E35A);
    const double modelAcc = 0.954; // val accuracy (Top-1) from latest training
    const int dsTrain = 35545;
    const int dsVal = 7616;
    const int dsTest = 7617;


    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(
                name: _name,
                photoUrl: _photoUrl,
                primary: primary,
              ),
              const SizedBox(height: 14),

              _PointsRankCard(
                loading: _loading,
                points: _points,
                streak: _streak,
                primary: primary,
              ),
              const SizedBox(height: 18),

              Center(
                child: _ScanCta(
                  primary: primary,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ScanCameraScreen()),
                    );
                    await _load();
                  },
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.72),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFE2EEE7)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Chụp 1 vật', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF6B7280))),
                      SizedBox(width: 8),
                      Icon(Icons.arrow_forward_rounded, size: 14, color: Color(0xFF9CA3AF)),
                      SizedBox(width: 8),
                      Text('AI phân loại', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF6B7280))),
                      SizedBox(width: 8),
                      Icon(Icons.arrow_forward_rounded, size: 14, color: Color(0xFF9CA3AF)),
                      SizedBox(width: 8),
                      Text('Hướng dẫn', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF6B7280))),
                    ],
                  ),
                ),
              ),


              const SizedBox(height: 22),
              const Text('Tiện ích nhanh', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.05,
                children: [
                  _QuickActionCard(
                    title: 'Hướng dẫn',
                    subtitle: '6 nhóm rác • Cách xử lý',
                    icon: Icons.menu_book_rounded,
                    bg: const Color(0xFFEAF3ED),
                    iconColor: const Color(0xFF19E35A),
                    onTap: () => _openGuidePicker(context),
                  ),
                  _QuickActionCard(
                    title: 'Bản đồ',
                    subtitle: 'Điểm thu gom • Chỉ đường',
                    icon: Icons.map_rounded,
                    bg: const Color(0xFFEAF6FF),
                    iconColor: const Color(0xFF1976D2),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MapScreen(
                          title: 'Điểm thu gom gần bạn',
                          source: 'home',
                          highlightNearest: true,
                        ),
                      ),
                    ),
                  ),
                  _QuickActionCard(
                    title: 'Thử thách',
                    subtitle: 'Nhiệm vụ xanh • Nhận điểm',
                    icon: Icons.emoji_events_rounded,
                    bg: const Color(0xFFFFF2DE),
                    iconColor: const Color(0xFFEF6C00),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RewardsScreen())),
                  ),
                  _QuickActionCard(
                    title: 'Thành tích',
                    subtitle: 'Hồ sơ • Huy hiệu & thống kê',
                    icon: Icons.star_rounded,
                    bg: const Color(0xFFF3E8FF),
                    iconColor: const Color(0xFF7C3AED),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
                  ),
                ],
              ),

              const SizedBox(height: 18),
              const Text('Tính năng sắp ra mắt', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.05,
                children: [
                  Stack(
                    children: [
                      _QuickActionCard(
                        title: 'Hội nhóm',
                        subtitle: 'Tạo nhóm • Bảng xếp hạng',
                        icon: Icons.groups_rounded,
                        bg: const Color(0xFFEAF3ED),
                        iconColor: const Color(0xFF19E35A),
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Hội nhóm đang được phát triển.')),
                          );
                        },
                      ),
                      const Positioned(
                        top: 10,
                        right: 10,
                        child: IgnorePointer(child: _ComingSoonBadge()),
                      ),
                    ],
                  ),
                  Stack(
                    children: [
                      _QuickActionCard(
                        title: 'Map nâng cao',
                        subtitle: 'Gần bạn • Lọc theo loại rác',
                        icon: Icons.map_outlined,
                        bg: const Color(0xFFEAF6FF),
                        iconColor: const Color(0xFF1976D2),
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Bản đồ nâng cao đang được phát triển.')),
                          );
                        },
                      ),
                      const Positioned(
                        top: 10,
                        right: 10,
                        child: IgnorePointer(child: _ComingSoonBadge()),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Lịch sử gần đây', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
                  TextButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
                    child: Text('Xem tất cả', style: TextStyle(color: primary, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              if (_loading)
                const _SkeletonHistory()
              else if (_history.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2EEE7)),
                  ),
                  child: const Text(
                    'Chưa có hoạt động nào. Hãy thử chụp & phân loại một món rác nhé!',
                    style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF6B7280)),
                  ),
                )
              else
                Column(
                  children: _history.take(3).map((e) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _HistoryTile(
                        e: e,
                        primary: primary,
                        onFixLabel: () {
                          // For now: send user to profile where history lives.
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen()));
                        },
                      ),
                    );
                  }).toList(),
                ),

              const SizedBox(height: 14),
              _ModelHint(
                acc: modelAcc,
                trainN: dsTrain,
                valN: dsVal,
                testN: dsTest,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openGuidePicker(BuildContext context) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        final items = <({String key, WasteGuide guide})>[
          (key: 'organic', guide: kOrganicGuide),
          (key: 'plastic', guide: kPlasticGuide),
          (key: 'paper', guide: kPaperGuide),
          (key: 'metal_glass', guide: kMetalGlassGuide),
          (key: 'inorganic_other', guide: kInorganicOtherGuide),
          (key: 'hazardous', guide: kHazardousGuide),
        ];

        return SafeArea(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final g = items[i].guide;
              return ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                tileColor: const Color(0xFFF6F8F7),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.recycling_rounded, color: Theme.of(context).colorScheme.primary),
                ),
                title: Text(g.title, style: const TextStyle(fontWeight: FontWeight.w900)),
                subtitle: Text(g.summary, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.pop(ctx, items[i].key),
              );
            },
          ),
        );
      },
    );

    if (!mounted || selected == null) return;

    final label = {
      'organic': kOrganicGuide.title,
      'plastic': kPlasticGuide.title,
      'paper': kPaperGuide.title,
      'metal_glass': kMetalGlassGuide.title,
      'inorganic_other': kInorganicOtherGuide.title,
      'hazardous': kHazardousGuide.title,
    }[selected] ?? 'Hướng dẫn';

    _openResult(context, key: selected, label: label, confidence: 1.0);
  }

  void _openResult(
    BuildContext context, {
    required String key,
    required String label,
    required double confidence,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WasteResultScreen(
          predictedKey: key,
          predictedLabel: label,
          confidence: confidence,
          imageAsset: 'assets/images/demo_bottle.webp',
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final Color primary;

  const _Header({required this.name, required this.photoUrl, required this.primary});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              colors: [primary.withValues(alpha: 0.95), primary.withValues(alpha: 0.65)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: primary.withValues(alpha: 0.25),
                blurRadius: 18,
                offset: const Offset(0, 10),
              )
            ],
          ),
          alignment: Alignment.center,
          child: Image.asset('assets/images/logoECOMeSort1.png', fit: BoxFit.contain),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ECOMeSort',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.2, color: Color(0xFF19E35A)),
              ),
              const SizedBox(height: 2),
              Text(
                'Chào, $name!',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
        Container(
          width: 40,
          height: 40,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: primary.withValues(alpha: 0.25)),
          ),
          child: ClipOval(
            child: Image(
              image: photoUrl != null && photoUrl!.isNotEmpty
                  ? NetworkImage(photoUrl!)
                  : const AssetImage('assets/images/avatar.webp') as ImageProvider,
              fit: BoxFit.cover,
            ),
          ),
        ),
      ],
    );
  }
}

class _PointsRankCard extends StatelessWidget {
  final bool loading;
  final int points;
  final int streak;
  final Color primary;

  const _PointsRankCard({
    required this.loading,
    required this.points,
    required this.streak,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    final info = _RankInfo.fromPoints(points);
    final progress = info.nextThreshold == null
        ? 1.0
        : ((points - info.currentThreshold) / (info.nextThreshold! - info.currentThreshold)).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2EEE7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 22,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Điểm tích lũy', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF9CA3AF), letterSpacing: 1.2)),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      loading ? '…' : '$points',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: primary),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'pts',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: primary.withOpacity(0.85)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.local_fire_department_rounded, size: 14, color: const Color(0xFFEF6C00).withOpacity(0.95)),
                    const SizedBox(width: 6),
                    Text(
                      loading ? '…' : '$streak ngày liên tiếp',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF6B7280)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(width: 1, height: 46, color: const Color(0xFFE5E7EB)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Hạng hiện tại', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF9CA3AF), letterSpacing: 1.2)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: info.dotColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      loading ? '…' : info.name,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  info.nextLabelText,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF6B7280)),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    minHeight: 6,
                    value: loading ? 0.2 : progress,
                    backgroundColor: const Color(0xFFE5E7EB),
                    valueColor: AlwaysStoppedAnimation<Color>(primary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanCta extends StatelessWidget {
  final Color primary;
  final VoidCallback onTap;

  const _ScanCta({required this.primary, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 210,
        height: 210,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [primary.withValues(alpha: 0.95), primary.withOpacity(0.75), primary.withValues(alpha: 0.95)],
            radius: 0.95,
          ),
          boxShadow: [
            BoxShadow(color: primary.withOpacity(0.35), blurRadius: 42, offset: const Offset(0, 18)),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.camera_enhance_rounded, size: 62, color: Colors.white),
            SizedBox(height: 8),
            Text(
              'CHỤP &\nPHÂN LOẠI',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.2, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color bg;
  final Color iconColor;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.bg,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        // Giảm nhẹ padding để tránh RenderFlex overflow trên một số máy (font scale/DP nhỏ).
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE2EEE7)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: iconColor),
            ),
            const SizedBox(height: 10),
            // Expanded giúp phần text tự co lại trong ô GridView, tránh overflow vài pixel.
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF374151)),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF6B7280)),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  final PointsEvent e;
  final Color primary;
  final VoidCallback onFixLabel;

  const _HistoryTile({required this.e, required this.primary, required this.onFixLabel});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2EEE7)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 16, offset: const Offset(0, 10)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(_iconForTitle(e.title), color: primary.withOpacity(0.9)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
                const SizedBox(height: 2),
                Text(_timeLabel(e.at), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF6B7280))),
              ],
            ),
          ),
          // Right side: keep points + feedback separated and aligned,
          // avoid looking cramped when title is long.
          SizedBox(
            width: 78,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '+${e.points}',
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: primary),
                ),
                const SizedBox(height: 4),
                InkWell(
                  onTap: onFixLabel,
                  borderRadius: BorderRadius.circular(10),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Text(
                      'Sai nhãn?',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF64748B),
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static IconData _iconForTitle(String t) {
    final s = t.toLowerCase();
    if (s.contains('pin') || s.contains('bóng') || s.contains('hazard')) return Icons.battery_alert_rounded;
    if (s.contains('giấy') || s.contains('paper') || s.contains('carton')) return Icons.receipt_long_rounded;
    if (s.contains('nhựa') || s.contains('plastic') || s.contains('chai')) return Icons.water_drop_rounded;
    if (s.contains('hữu cơ') || s.contains('organic') || s.contains('thức ăn')) return Icons.eco_rounded;
    if (s.contains('kim loại') || s.contains('lon') || s.contains('thủy tinh')) return Icons.recycling_rounded;
    return Icons.check_circle_rounded;
  }

  static String _two(int v) => v.toString().padLeft(2, '0');

  static String _timeLabel(DateTime at) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(at.year, at.month, at.day);
    final hm = '${_two(at.hour)}:${_two(at.minute)}';
    if (day == today) return 'Hôm nay, $hm';
    if (day == today.subtract(const Duration(days: 1))) return 'Hôm qua, $hm';
    return '${_two(at.day)}/${_two(at.month)}, $hm';
  }
}

class _SkeletonHistory extends StatelessWidget {
  const _SkeletonHistory();

  @override
  Widget build(BuildContext context) {
    Widget line({double w = double.infinity}) {
      return Container(
        height: 10,
        width: w,
        decoration: BoxDecoration(color: Colors.black.withOpacity(0.06), borderRadius: BorderRadius.circular(999)),
      );
    }

    Widget tile() {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2EEE7)),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: Colors.black.withOpacity(0.06), borderRadius: BorderRadius.circular(14)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  line(w: 160),
                  const SizedBox(height: 8),
                  line(w: 120),
                ],
              ),
            ),
            const SizedBox(width: 12),
            line(w: 34),
          ],
        ),
      );
    }

    return Column(
      children: const [
        SizedBox(height: 4),
        _SkeletonTile(),
        SizedBox(height: 10),
        _SkeletonTile(),
        SizedBox(height: 10),
        _SkeletonTile(),
      ],
    );
  }
}

class _SkeletonTile extends StatelessWidget {
  const _SkeletonTile();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2EEE7)),
      ),
      child: Row(
        children: [
          Container(width: 42, height: 42, decoration: BoxDecoration(color: Colors.black.withOpacity(0.06), borderRadius: BorderRadius.circular(14))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(height: 10, width: 160, decoration: BoxDecoration(color: Colors.black.withOpacity(0.06), borderRadius: BorderRadius.circular(999))),
                const SizedBox(height: 8),
                Container(height: 10, width: 120, decoration: BoxDecoration(color: Colors.black.withOpacity(0.06), borderRadius: BorderRadius.circular(999))),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(height: 10, width: 34, decoration: BoxDecoration(color: Colors.black.withOpacity(0.06), borderRadius: BorderRadius.circular(999))),
        ],
      ),
    );
  }
}

class _RankInfo {
  final String name;
  final int currentThreshold;
  final int? nextThreshold;
  final Color dotColor;

  const _RankInfo({
    required this.name,
    required this.currentThreshold,
    required this.nextThreshold,
    required this.dotColor,
  });

  String get nextLabelText {
    if (nextThreshold == null) return 'Đạt hạng cao nhất';
    return 'Đến ${_nextName(name)}';
  }

  static String _nextName(String current) {
    return switch (current) {
      'Đồng' => 'Bạc',
      'Bạc' => 'Vàng',
      'Vàng' => 'Bạch kim',
      _ => 'hạng mới',
    };
  }

  static _RankInfo fromPoints(int points) {
    // Simple thresholds for demo UX.
    if (points >= 1000) {
      return const _RankInfo(name: 'Bạch kim', currentThreshold: 1000, nextThreshold: null, dotColor: Color(0xFF60A5FA));
    }
    if (points >= 500) {
      return const _RankInfo(name: 'Vàng', currentThreshold: 500, nextThreshold: 1000, dotColor: Color(0xFFF59E0B));
    }
    if (points >= 200) {
      return const _RankInfo(name: 'Bạc', currentThreshold: 200, nextThreshold: 500, dotColor: Color(0xFF19E35A));
    }
    return const _RankInfo(name: 'Đồng', currentThreshold: 0, nextThreshold: 200, dotColor: Color(0xFF9CA3AF));
  }
}


class _ModelHint extends StatelessWidget {
  final double acc;
  final int trainN;
  final int valN;
  final int testN;

  const _ModelHint({
    required this.acc,
    required this.trainN,
    required this.valN,
    required this.testN,
  });

  String _fmt(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final idxFromEnd = s.length - i;
      buf.write(s[i]);
      if (idxFromEnd > 1 && idxFromEnd % 3 == 1) buf.write(',');
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final style = const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: Color(0xFF6B7280),
      height: 1.35,
    );

    final approx = (acc * 100).round(); // keep it "humble"
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('• Độ chính xác ước tính: ~$approx% (Beta)', style: style),
        Text('• Bộ dữ liệu: ${_fmt(trainN)} train • ${_fmt(valN)} val • ${_fmt(testN)} test', style: style),
        Text('• AI xử lý trên thiết bị • Không tải ảnh lên server', style: style),
      ],
    );
  }
}


class _ComingSoonBadge extends StatelessWidget {
  const _ComingSoonBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2FF), // very light indigo
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: const Text(
        'SẮP RA MẮT',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: Color(0xFF6366F1),
        ),
      ),
    );
  }
}

