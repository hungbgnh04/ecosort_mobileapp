import 'package:flutter/material.dart';

import '../data/waste_guides.dart';
import '../services/points_service.dart';
import '../services/user_profile_service.dart';
import 'community_screen.dart';
import 'map_screen.dart';
import 'profile_screen.dart';
import 'rewards_screen.dart';
import 'scan_camera_screen.dart';
import 'waste_result_screen.dart';

/// Trang chủ bản tối ưu hiệu năng.
///
/// Lý do refactor:
/// - Bản cũ dùng SingleChildScrollView + GridView shrinkWrap + nhiều shadow/gradient.
/// - Trên emulator/thiết bị yếu có thể gây jank, log RenderEngineTimes maximum size[64]
///   và cảm giác app bị treo khi kéo lên/xuống.
/// - Bản này dùng một ListView chính, section nhẹ, không nested scroll.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const Color _primary = Color(0xFF2D1676);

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
      if (identical(_loadFuture, future)) {
        _loadFuture = null;
      }
    });
    return future;
  }

  Future<void> _loadInternal() async {
    try {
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
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
          children: [
            _Header(name: _name, photoUrl: _photoUrl),
            const SizedBox(height: 14),
            _PointsCard(loading: _loading, points: _points, streak: _streak),
            const SizedBox(height: 18),
            Center(
              child: _ScanButton(
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const ScanCameraScreen()));
                  await _load();
                },
              ),
            ),
            const SizedBox(height: 18),
            const _SectionTitle('Tiện ích nhanh'),
            const SizedBox(height: 10),
            _ActionGridLite(
              children: [
                _ActionTile(
                  title: 'Hướng dẫn',
                  subtitle: '6 nhóm rác',
                  icon: Icons.menu_book_rounded,
                  color: _primary,
                  onTap: () => _openGuidePicker(context),
                ),
                _ActionTile(
                  title: 'Bản đồ',
                  subtitle: 'Điểm thu gom',
                  icon: Icons.map_rounded,
                  color: const Color(0xFF1976D2),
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
                _ActionTile(
                  title: 'Thử thách',
                  subtitle: 'Nhận điểm xanh',
                  icon: Icons.emoji_events_rounded,
                  color: const Color(0xFFEF6C00),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RewardsScreen())),
                ),
                _ActionTile(
                  title: 'Thành tích',
                  subtitle: 'Hồ sơ xanh',
                  icon: Icons.star_rounded,
                  color: const Color(0xFF7C3AED),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const _SectionTitle('Cộng đồng & bản đồ'),
            const SizedBox(height: 10),
            _ActionGridLite(
              children: [
                _ActionTile(
                  title: 'Hội nhóm',
                  subtitle: 'Thi đua xanh',
                  icon: Icons.groups_rounded,
                  color: _primary,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CommunityScreen())),
                ),
                _ActionTile(
                  title: 'Map nâng cao',
                  subtitle: 'Lọc loại rác',
                  icon: Icons.map_outlined,
                  color: const Color(0xFF1976D2),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const MapScreen(
                        title: 'Bản đồ thu gom nâng cao',
                        source: 'home_advanced',
                        highlightNearest: true,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                const Expanded(child: _SectionTitle('Lịch sử gần đây')),
                TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
                  child: const Text('Xem tất cả', style: TextStyle(color: _primary, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (_loading)
              const _LiteCard(child: Text('Đang tải lịch sử...', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF6B7280))))
            else if (_history.isEmpty)
              const _LiteCard(child: Text('Chưa có hoạt động nào. Hãy thử chụp & phân loại một món rác nhé!', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF6B7280))))
            else
              ..._history.take(3).map(
                    (e) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _HistoryTile(
                        e: e,
                        onFixLabel: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
                      ),
                    ),
                  ),
            const SizedBox(height: 14),
            const _ModelHintLite(),
          ],
        ),
      ),
    );
  }

  Future<void> _openGuidePicker(BuildContext context) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) {
        final items = <({String key, WasteGuide guide})>[
          (key: 'hazardous', guide: kHazardousGuide),
          (key: 'metal', guide: kMetalGuide),
          (key: 'organic', guide: kOrganicGuide),
          (key: 'paper_carton', guide: kPaperCartonGuide),
          (key: 'plastic', guide: kPlasticGuide),
          (key: 'rubber_tire', guide: kRubberTireGuide),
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
                tileColor: const Color(0xFFFAFAFC),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: _primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.recycling_rounded, color: _primary),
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
    final guide = guideForKey(selected);
    _openResult(context, key: selected, label: guide.title);
  }

  void _openResult(BuildContext context, {required String key, required String label}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WasteResultScreen(
          predictedKey: key,
          predictedLabel: label,
          confidence: 1.0,
          imageAsset: 'assets/images/demo_bottle.webp',
          allowGuideSteps: false,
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
          alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0xFF2D1676), borderRadius: BorderRadius.circular(14)),
          child: Image.asset('assets/images/logoECOMeSort1.png', fit: BoxFit.contain),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('ECOMeSort', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.2, color: Color(0xFF2D1676))),
              const SizedBox(height: 2),
              Text('Chào, $name!', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            ],
          ),
        ),
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x332D1676))),
          clipBehavior: Clip.antiAlias,
          child: Image(
            image: photoUrl != null && photoUrl!.isNotEmpty ? NetworkImage(photoUrl!) : const AssetImage('assets/images/avatar.webp') as ImageProvider,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const Icon(Icons.person_rounded, color: Color(0xFF2D1676)),
          ),
        ),
      ],
    );
  }
}

class _PointsCard extends StatelessWidget {
  final bool loading;
  final int points;
  final int streak;
  const _PointsCard({required this.loading, required this.points, required this.streak});

  @override
  Widget build(BuildContext context) {
    final rank = _rankName(points);
    return _LiteCard(
      child: Row(
        children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Điểm tích lũy', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF9CA3AF), letterSpacing: 1.1)),
              const SizedBox(height: 4),
              Text(loading ? '…' : '$points pts', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Color(0xFF2D1676))),
            ]),
          ),
          Container(width: 1, height: 44, color: const Color(0xFFE5E7EB)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Hạng hiện tại', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF9CA3AF), letterSpacing: 1.1)),
              const SizedBox(height: 6),
              Text(loading ? '…' : rank, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
              const SizedBox(height: 5),
              Text(loading ? '…' : '$streak ngày liên tiếp', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF6B7280))),
            ]),
          ),
        ],
      ),
    );
  }

  static String _rankName(int points) {
    if (points >= 1000) return 'Eco Master';
    if (points >= 500) return 'Eco Hero';
    if (points >= 200) return 'Green Builder';
    if (points >= 50) return 'Eco Learner';
    return 'Green Starter';
  }
}

class _ScanButton extends StatelessWidget {
  final VoidCallback onTap;
  const _ScanButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 180,
        height: 180,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF2D1676)),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.camera_enhance_rounded, size: 56, color: Colors.white),
            SizedBox(height: 8),
            Text('CHỤP &\nPHÂN LOẠI', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.2, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900));
  }
}

class _ActionGridLite extends StatelessWidget {
  final List<Widget> children;
  const _ActionGridLite({required this.children});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: children.map((child) {
        final width = (MediaQuery.of(context).size.width - 48) / 2;
        return SizedBox(width: width, child: child);
      }).toList(),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _ActionTile({required this.title, required this.subtitle, required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 126,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE7E1F4))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 42, height: 42, decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: color)),
          const Spacer(),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF374151))),
          const SizedBox(height: 4),
          Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF6B7280))),
        ]),
      ),
    );
  }
}

class _LiteCard extends StatelessWidget {
  final Widget child;
  const _LiteCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE7E1F4))),
      child: child,
    );
  }
}

class _HistoryTile extends StatelessWidget {
  final PointsEvent e;
  final VoidCallback onFixLabel;
  const _HistoryTile({required this.e, required this.onFixLabel});

  @override
  Widget build(BuildContext context) {
    final sign = e.points >= 0 ? '+' : '';
    return _LiteCard(
      child: Row(children: [
        Container(width: 42, height: 42, decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.check_circle_rounded, color: Color(0xFF2D1676))),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 2),
            Text(_timeLabel(e.at), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF6B7280))),
          ]),
        ),
        const SizedBox(width: 8),
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$sign${e.points}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF2D1676))),
          InkWell(onTap: onFixLabel, child: const Padding(padding: EdgeInsets.symmetric(vertical: 4), child: Text('Sai nhãn?', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B), decoration: TextDecoration.underline)))),
        ]),
      ]),
    );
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

class _ModelHintLite extends StatelessWidget {
  const _ModelHintLite();

  @override
  Widget build(BuildContext context) {
    return const _LiteCard(
      child: Text(
        'AI phân loại rác hỗ trợ nhận diện nhanh. Kết quả nên được xác nhận lại trước khi xử lý rác nguy hại.',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF6B7280)),
      ),
    );
  }
}
