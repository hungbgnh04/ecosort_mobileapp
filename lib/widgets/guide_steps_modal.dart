import 'package:flutter/material.dart';

import '../data/waste_guides.dart';

/// Modal hướng dẫn xử lý theo từng bước, dùng icon card đồng bộ với màn hình kết quả.
class GuideStepsModal extends StatefulWidget {
  final WasteGuide guide;
  final Future<void> Function(int earnedPoints) onFinish;

  const GuideStepsModal({
    super.key,
    required this.guide,
    required this.onFinish,
  });

  @override
  State<GuideStepsModal> createState() => _GuideStepsModalState();
}

class _GuideStepsModalState extends State<GuideStepsModal> {
  int _index = 0;
  int _earned = 0;

  bool get _isLast => _index == widget.guide.steps.length - 1;

  Future<void> _next() async {
    final step = widget.guide.steps[_index];
    _earned += step.points;

    if (_isLast) {
      await widget.onFinish(_earned);
      if (mounted) Navigator.pop(context);
      return;
    }

    setState(() => _index++);
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    const border = Color(0xFFE7E1F4);
    final maxDialogHeight = MediaQuery.of(context).size.height - 48;
    final steps = widget.guide.steps;
    final step = steps[_index];

    Widget bodyText(String text) {
      final lines = text.split('\n');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                line,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.45,
                  color: Color(0xFF6B6B72),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      );
    }

    Widget dots() {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(steps.length, (i) {
          final active = i == _index;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            height: 6,
            width: active ? 22 : 6,
            decoration: BoxDecoration(
              color: active ? primary : const Color(0xFFE5E7EB),
              borderRadius: BorderRadius.circular(999),
            ),
          );
        }),
      );
    }

    Widget stepIcon({double size = 54, double iconSize = 31, double radius = 16}) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: step.iconBg ?? _fallbackIconBg(widget.guide.category, _index),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: const Color(0xFFD8D2E8)),
        ),
        child: Icon(
          step.icon ?? _fallbackIcon(widget.guide.category, _index),
          size: iconSize,
          color: const Color(0xFF111827),
        ),
      );
    }

    Widget iconFrame() {
      return Container(
        width: double.infinity,
        height: MediaQuery.of(context).size.height < 720 ? 150 : 190,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: border),
        ),
        child: Center(
          child: stepIcon(size: 94, iconSize: 54, radius: 24),
        ),
      );
    }

    Widget completionPill() {
      if (!_isLast) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFC107).withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFFC107).withValues(alpha: 0.20)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.stars_rounded, color: const Color(0xFFFFC107).withValues(alpha: 0.95)),
              const SizedBox(width: 8),
              Text(
                '+$_earned Điểm thưởng Xanh',
                style: TextStyle(
                  color: const Color(0xFFFFC107).withValues(alpha: 0.95),
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget stepCard() {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              step.title,
              style: const TextStyle(
                fontSize: 21,
                height: 1.22,
                fontWeight: FontWeight.w900,
                color: Color(0xFF111111),
              ),
            ),
            const SizedBox(height: 8),
            bodyText(step.body),
            completionPill(),
          ],
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(color: Colors.black.withValues(alpha: 0.50)),
            ),
          ),
          Center(
            child: Container(
              width: MediaQuery.of(context).size.width - 34,
              constraints: BoxConstraints(maxWidth: 420, maxHeight: maxDialogHeight),
              decoration: BoxDecoration(
                color: const Color(0xFFFCF8FF),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 40,
                    offset: const Offset(0, 22),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.guide.title,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.black),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close_rounded, color: Colors.black54),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            iconFrame(),
                            const SizedBox(height: 14),
                            stepCard(),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    dots(),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _next,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2D1676),
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(54),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        child: Text(
                          _isLast ? 'Kết thúc & Nhận điểm' : 'Bước kế tiếp',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

IconData _fallbackIcon(WasteCategory category, int index) {
  final icons = switch (category) {
    WasteCategory.hazardous => [
        Icons.warning_amber_rounded,
        Icons.block,
        Icons.inventory_2_outlined,
        Icons.label_outline,
        Icons.shield_outlined,
        Icons.location_on_outlined,
      ],
    WasteCategory.metal => [
        Icons.search,
        Icons.water_drop_outlined,
        Icons.compress,
        Icons.shield_outlined,
        Icons.recycling,
      ],
    WasteCategory.organic => [
        Icons.remove_circle_outline,
        Icons.water_drop_outlined,
        Icons.delete_outline,
        Icons.compost,
      ],
    WasteCategory.paperCarton => [
        Icons.dry,
        Icons.fact_check_outlined,
        Icons.unfold_more,
        Icons.recycling,
      ],
    WasteCategory.plastic => [
        Icons.water_drop_outlined,
        Icons.cleaning_services_outlined,
        Icons.compress,
        Icons.recycling,
      ],
    WasteCategory.rubberTire => [
        Icons.tire_repair_outlined,
        Icons.water_drop_outlined,
        Icons.inventory_2_outlined,
        Icons.location_on_outlined,
      ],
  };
  return icons[index % icons.length];
}

Color _fallbackIconBg(WasteCategory category, int index) {
  final colors = switch (category) {
    WasteCategory.hazardous => [
        const Color(0xFFFFE8E8),
        const Color(0xFFFFF2DE),
        const Color(0xFFF2F6F4),
        const Color(0xFFFFF2DE),
        const Color(0xFFEAF2FF),
        const Color(0xFFF2EFFA),
      ],
    WasteCategory.metal => [
        const Color(0xFFF2F6F4),
        const Color(0xFFEAF2FF),
        const Color(0xFFFFF2DE),
        const Color(0xFFFFE8E8),
        const Color(0xFFF2EFFA),
      ],
    WasteCategory.organic => [
        const Color(0xFFE9F7EE),
        const Color(0xFFEAF2FF),
        const Color(0xFFFFF2DE),
        const Color(0xFFF2EFFA),
      ],
    WasteCategory.paperCarton => [
        const Color(0xFFF2EFFA),
        const Color(0xFFF2F6F4),
        const Color(0xFFFFF2DE),
        const Color(0xFFEAF2FF),
      ],
    WasteCategory.plastic => [
        const Color(0xFFEAF2FF),
        const Color(0xFFF2F6F4),
        const Color(0xFFFFF2DE),
        const Color(0xFFF2EFFA),
      ],
    WasteCategory.rubberTire => [
        const Color(0xFFF2F6F4),
        const Color(0xFFEAF2FF),
        const Color(0xFFFFF2DE),
        const Color(0xFFF2EFFA),
      ],
  };
  return colors[index % colors.length];
}
