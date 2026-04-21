import 'package:flutter/material.dart';

import '../services/points_service.dart';

/// Rewards screen (light theme to match Home).
///
/// This is a placeholder for vouchers / missions. For now it shows
/// the user's "Điểm xanh" + streak so the UI feels complete.
class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  int _points = 0;
  int _streak = 0;
  bool _loading = true;

  Future<void> _load() async {
    final pts = await PointsService.instance.getTotal();
    final streak = await PointsService.instance.getStreak();
    if (!mounted) return;
    setState(() {
      _points = pts;
      _streak = streak;
      _loading = false;
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF19E35A);
    const cardBg = Color(0xFFEAF3ED);

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: const Text('Điểm thưởng', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          children: [
            // Summary cards (same look as Home)
            Row(
              children: [
                Expanded(
                  child: _Card(
                    bg: cardBg,
                    icon: Icons.eco_outlined,
                    title: 'Điểm xanh',
                    value: _loading ? '…' : '$_points',
                    suffix: 'điểm',
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _Card(
                    bg: cardBg,
                    icon: Icons.local_fire_department_outlined,
                    title: 'Chuỗi ngày',
                    value: _loading ? '…' : '$_streak',
                    suffix: 'ngày',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sắp có', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  SizedBox(height: 8),
                  Text(
                    'Bạn có thể tích điểm khi hoàn thành các bước xử lý rác.\nSắp tới màn này sẽ có: nhiệm vụ, voucher, đổi quà.',
                    style: TextStyle(height: 1.35, color: Colors.black87),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {},
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: green.withValues(alpha: 0.18), shape: BoxShape.circle),
                      child: const Icon(Icons.card_giftcard, color: green),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text('Đổi quà (sắp có)', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    const Icon(Icons.chevron_right, color: Colors.black45),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Color bg;
  final IconData icon;
  final String title;
  final String value;
  final String suffix;

  const _Card({
    required this.bg,
    required this.icon,
    required this.title,
    required this.value,
    required this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF19E35A);
    return Container(
      height: 92,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: green.withValues(alpha: 0.18), shape: BoxShape.circle),
            child: Icon(icon, color: green),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('$value $suffix', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
