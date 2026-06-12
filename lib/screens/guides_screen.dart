import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../data/waste_guides.dart';
import '../services/points_service.dart';
import '../widgets/guide_steps_modal.dart';

class GuidesScreen extends StatelessWidget {
  const GuidesScreen({super.key});

  static const _items = [
    ('hazardous', Icons.warning_amber_rounded, Color(0xFFBA1A1A)),
    ('inorganic_other', Icons.delete_outline_rounded, Color(0xFF6B7280)),
    ('metal_glass', Icons.wine_bar_rounded, Color(0xFF64748B)),
    ('organic', Icons.compost_rounded, Color(0xFF1F8A5B)),
    ('paper', Icons.inventory_2_rounded, Color(0xFFB7791F)),
    ('plastic', Icons.local_drink_rounded, Color(0xFF4D41DF)),
  ];

  Future<void> _openGuide(BuildContext context, String key) async {
    final guide = guideForKey(key);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => GuideStepsModal(
        guide: guide,
        onFinish: (points) async {
          await PointsService.instance.awardForGuideCompletion(
            guideId: guide.id,
            points: points,
            title: 'Hoàn thành hướng dẫn: ${guide.title}',
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
        children: [
          const Text(
            'Cẩm nang phân loại',
            style: TextStyle(
              color: EcoTheme.ink,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Chọn một nhóm rác để xem quy trình xử lý đúng và nhận điểm xanh.',
            style: TextStyle(color: EcoTheme.muted, fontSize: 14, height: 1.45),
          ),
          const SizedBox(height: 18),
          for (final item in _items) ...[
            _GuideCard(
              guide: guideForKey(item.$1),
              icon: item.$2,
              color: item.$3,
              onTap: () => _openGuide(context, item.$1),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _GuideCard extends StatelessWidget {
  final WasteGuide guide;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _GuideCard({
    required this.guide,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: EcoTheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: EcoTheme.outlineVariant),
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    guide.title,
                    style: const TextStyle(
                      color: EcoTheme.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    guide.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: EcoTheme.muted,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: EcoTheme.primary),
          ],
        ),
      ),
    );
  }
}
