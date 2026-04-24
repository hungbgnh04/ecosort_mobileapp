import 'package:flutter/material.dart';

import '../data/waste_guides.dart';

/// Modal hướng dẫn xử lý theo từng bước.
///
/// v2: Đồng bộ theme với toàn dự án (light + UTC purple),
/// tránh giao diện neon/dark khác biệt.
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
  final PageController _controller = PageController();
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
    _controller.nextPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    const border = Color(0xFFE7E1F4);

    final steps = widget.guide.steps;
    final step = steps[_index];

    Widget stepBodyText(String text, {TextAlign align = TextAlign.left}) {
      final lines = text.split('\n');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                line,
                textAlign: align,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.45,
                  color: Color(0xFF334155),
                  fontWeight: FontWeight.w500,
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

    Widget hero(GuideStep s) {
      final asset = s.imageAsset;

      return Container(
        width: double.infinity,
        height: 240,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: const Color(0xFFFAFAFC),
          border: Border.all(color: border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: asset == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.recycling, size: 72, color: const Color(0xFF2D1676)),
                      const SizedBox(height: 10),
                      const Text(
                        'Minh hoạ',
                        style: TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                )
              : Image.asset(
                  asset,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Center(
                    child: Text(
                      'Không load được ảnh\n$asset',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
        ),
      );
    }

    Widget lastStepBody() {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: primary.withValues(alpha: 0.22)),
            ),
            child: const Text(
              'HOÀN THÀNH',
              style: TextStyle(
                color: Color(0xFF2D1676),
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            step.title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.black),
          ),
          const SizedBox(height: 8),
          stepBodyText(step.body, align: TextAlign.left),
          const SizedBox(height: 14),
          Container(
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
        ],
      );
    }

    Widget normalStepBody() {
      return Column(
        children: [
          Text(
            step.title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.black),
          ),
          const SizedBox(height: 8),
          stepBodyText(step.body, align: TextAlign.left),
        ],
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
              constraints: const BoxConstraints(maxWidth: 420),
              decoration: BoxDecoration(
                color: Colors.white,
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

                    hero(step),
                    const SizedBox(height: 14),

                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFAFAFC),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        children: [
                          if (_isLast) lastStepBody() else normalStepBody(),
                        ],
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
