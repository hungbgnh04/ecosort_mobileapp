import 'package:flutter/material.dart';

import '../data/waste_guides.dart';
import '../services/points_service.dart';
import '../services/rewards_firestore_service.dart';
import '../services/waste_guide_api_service.dart';
import '../utils/user_facing_error.dart';

/// Modal hướng dẫn xử lý theo từng bước, dùng icon card đồng bộ với màn hình kết quả.
///
/// Phase 1 upgrade:
/// - Ưu tiên tải checklist từ Spring Boot API theo category.
/// - Khi hoàn thành checklist server, cộng điểm qua backend /point_transactions.
/// - Nếu server lỗi hoặc user chưa đăng nhập, fallback về callback local cũ để app vẫn chạy được.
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
  bool _loadingServerGuide = true;
  bool _completing = false;
  WasteGuide? _serverGuide;
  int? _serverGuideId;

  WasteGuide get _activeGuide => _serverGuide ?? widget.guide;
  List<GuideStep> get _activeSteps =>
      _activeGuide.steps.isEmpty ? widget.guide.steps : _activeGuide.steps;
  bool get _usingServerGuide => _serverGuide != null && _serverGuideId != null;
  bool get _isLast => _activeSteps.isEmpty || _index == _activeSteps.length - 1;

  @override
  void initState() {
    super.initState();
    _loadServerGuide();
  }

  Future<void> _loadServerGuide() async {
    try {
      final dto = await WasteGuideApiService.instance.getGuide(
        _keyForCategory(widget.guide.category),
      );
      if (dto.steps.isEmpty) {
        throw Exception('Server guide không có bước hướng dẫn.');
      }
      if (!mounted) return;
      setState(() {
        _serverGuideId = dto.id;
        _serverGuide = WasteGuide(
          id: 'server_guide_${dto.id}',
          category: widget.guide.category,
          title: dto.title,
          summary: dto.summary ?? widget.guide.summary,
          includes: [
            if (dto.recommendedBin != null && dto.recommendedBin!.isNotEmpty)
              dto.recommendedBin!,
            dto.recyclable
                ? 'Có thể tái chế nếu sạch/khô đúng điều kiện'
                : 'Cần xử lý riêng theo hướng dẫn',
          ],
          steps: dto.steps
              .map(
                (s) => GuideStep(
                  title: s.title,
                  body: s.body,
                  points: s.points,
                  icon: _iconFromName(s.iconName),
                  iconBg: _fallbackIconBg(widget.guide.category, s.order - 1),
                  imageAsset: s.imageAsset,
                ),
              )
              .toList(),
        );
        _index = 0;
        _earned = 0;
        _loadingServerGuide = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingServerGuide = false;
        userFacingError(e, fallback: 'Đang dùng hướng dẫn offline.');
      });
    }
  }

  Future<void> _next() async {
    if (_completing || _activeSteps.isEmpty) return;
    final step = _activeSteps[_index];
    _earned += step.points;

    if (_isLast) {
      await _finishGuide();
      return;
    }

    setState(() => _index++);
  }

  Future<void> _finishGuide() async {
    if (_usingServerGuide) {
      setState(() => _completing = true);
      try {
        final result = await WasteGuideApiService.instance.completeGuide(
          _serverGuideId!,
        );
        if (result.earnedPoints > 0) {
          final title = 'Hoàn thành ${_activeGuide.title}';
          await PointsService.instance.addExternalReward(
            id: 'server-guide:${result.guideId}:${DateTime.now().millisecondsSinceEpoch}',
            title: title,
            points: result.earnedPoints,
          );
          try {
            await RewardsFirestoreService.instance.syncGuideAwardToFirestore(
              points: result.earnedPoints,
              title: title,
              guideId: 'server:${result.guideId}',
            );
          } catch (_) {
            // SQL completion remains valid if Firestore is temporarily unavailable.
          }
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Hoàn thành checklist server! +${result.earnedPoints} điểm - Tổng: ${result.totalPoints}',
            ),
          ),
        );
        Navigator.of(context).pop();
        await Future.delayed(const Duration(milliseconds: 200));
        if (!mounted) return;
        Navigator.of(context).popUntil((route) => route.isFirst);
        return;
      } catch (e) {
        if (mounted) {
          setState(() {
            userFacingError(
              e,
              fallback:
                  'Không thể đồng bộ điểm lúc này. Điểm local vẫn được lưu.',
            );
            _completing = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Server chưa ghi điểm được, dùng chế độ local: $e'),
            ),
          );
        }
      }
    }

    await widget.onFinish(_earned);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    const border = Color(0xFFE7E1F4);
    final maxDialogHeight = MediaQuery.of(context).size.height - 48;
    final guide = _activeGuide;
    final steps = _activeSteps;

    if (steps.isEmpty) {
      return _GuideErrorDialog(
        message: 'Không có bước hướng dẫn để hiển thị.',
        onClose: () => Navigator.pop(context),
      );
    }

    final safeIndex = _index.clamp(0, steps.length - 1).toInt();
    final step = steps[safeIndex];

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
          final active = i == safeIndex;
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

    Widget stepIcon({
      double size = 54,
      double iconSize = 31,
      double radius = 16,
    }) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: step.iconBg ?? _fallbackIconBg(guide.category, safeIndex),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: const Color(0xFFD8D2E8)),
        ),
        child: Icon(
          step.icon ?? _fallbackIcon(guide.category, safeIndex),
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
        child: Center(child: stepIcon(size: 94, iconSize: 54, radius: 24)),
      );
    }

    Widget completionPill() {
      if (!_isLast) return const SizedBox.shrink();
      final label = _usingServerGuide ? 'Điểm từ server' : 'Điểm local';
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFC107).withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFFFFC107).withValues(alpha: 0.20),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.stars_rounded,
                color: const Color(0xFFFFC107).withValues(alpha: 0.95),
              ),
              const SizedBox(width: 8),
              Text(
                '+$_earned $label',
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

    Widget serverStatusPill() {
      if (_loadingServerGuide) {
        return const _ServerStatusPill(
          icon: Icons.cloud_sync_rounded,
          text: 'Đang tải checklist từ server...',
          color: Color(0xFF2D1676),
        );
      }
      if (_usingServerGuide) {
        return const _ServerStatusPill(
          icon: Icons.cloud_done_rounded,
          text: 'Checklist từ Spring Boot + SQL Server',
          color: Color(0xFF1F8A5B),
        );
      }
      return _ServerStatusPill(
        icon: Icons.cloud_off_rounded,
        text: 'Đang dùng hướng dẫn offline',
        color: const Color(0xFFEF6C00),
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
            serverStatusPill(),
            const SizedBox(height: 12),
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
              constraints: BoxConstraints(
                maxWidth: 420,
                maxHeight: maxDialogHeight,
              ),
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
                            guide.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: Colors.black,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.black54,
                          ),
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
                        onPressed: _completing ? null : _next,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2D1676),
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(54),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: _completing
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                _isLast
                                    ? 'Kết thúc & Nhận điểm'
                                    : 'Bước kế tiếp',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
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

class _GuideErrorDialog extends StatelessWidget {
  final String message;
  final VoidCallback onClose;

  const _GuideErrorDialog({required this.message, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.50),
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(18),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Color(0xFFEF6C00),
                size: 42,
              ),
              const SizedBox(height: 10),
              const Text(
                'Không mở được hướng dẫn',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
              ),
              const SizedBox(height: 6),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 14),
              FilledButton(onPressed: onClose, child: const Text('Đóng')),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServerStatusPill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _ServerStatusPill({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _keyForCategory(WasteCategory category) {
  return switch (category) {
    WasteCategory.hazardous => 'hazardous',
    WasteCategory.inorganicOther => 'inorganic_other',
    WasteCategory.metal => 'metal_glass',
    WasteCategory.organic => 'organic',
    WasteCategory.paperCarton => 'paper',
    WasteCategory.plastic => 'plastic',
  };
}

IconData? _iconFromName(String? name) {
  return switch (name) {
    'search' => Icons.search,
    'water_drop' => Icons.water_drop_outlined,
    'compress' => Icons.compress,
    'recycling' => Icons.recycling,
    'check_circle' => Icons.check_circle_outline,
    'content_cut' => Icons.content_cut,
    'inventory_2' => Icons.inventory_2_outlined,
    'category' => Icons.category_outlined,
    'opacity' => Icons.opacity,
    'eco' => Icons.eco_outlined,
    'cleaning_services' => Icons.cleaning_services_outlined,
    'warning' => Icons.warning_amber_rounded,
    'health_and_safety' => Icons.health_and_safety_outlined,
    'inventory' => Icons.inventory_2_outlined,
    'block' => Icons.block,
    'place' => Icons.place_outlined,
    'layers' => Icons.layers_outlined,
    'construction' => Icons.construction_outlined,
    'local_shipping' => Icons.local_shipping_outlined,
    _ => null,
  };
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
    WasteCategory.inorganicOther => [
      Icons.filter_alt_outlined,
      Icons.health_and_safety_outlined,
      Icons.inventory_2_outlined,
      Icons.delete_outline_rounded,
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
    WasteCategory.inorganicOther => [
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
  };
  return colors[index % colors.length];
}
