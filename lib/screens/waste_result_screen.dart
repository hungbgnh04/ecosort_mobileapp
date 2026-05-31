import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../data/dropoff_points_hanoi.dart';
import '../data/waste_knowledge.dart';
import '../data/waste_guides.dart'
    hide
        WasteGuidePreset,
        PersonalizedWasteGuide,
        presetsForKey,
        personalizedGuideFor;
import '../ml/garbage_classifier.dart';
import '../services/points_service.dart';
import '../services/rewards_firestore_service.dart';

import '../widgets/guide_steps_modal.dart';
import 'map_screen.dart';
import 'package:url_launcher/url_launcher.dart';

/// Kết quả phân loại + hướng dẫn xử lý.
///
/// Yêu cầu thiết kế (bám res_screens):
/// - Giữ màu sắc/bố cục UTC purple + dark surface.
/// - Vừa quét xong: chỉ hiển thị "Hướng dẫn nhanh" (chung cho cả nhóm 6 lớp).
/// - Khi người dùng "Tối ưu" (tinh chỉnh tình trạng) hoặc "Xem chi tiết": mới hiển thị hướng dẫn chi tiết.
class WasteResultScreen extends StatefulWidget {
  final String predictedKey;
  final String predictedLabel;
  final double confidence;
  final List<MapEntry<int, double>>? top2;

  /// Nếu bạn truyền từ assets: 'assets/images/demo_bottle.webp'
  final String? imageAsset;

  /// Nếu bạn truyền từ camera/gallery: path file ảnh
  final String? imagePath;
  final bool allowGuideSteps;

  const WasteResultScreen({
    super.key,
    required this.predictedKey,
    required this.predictedLabel,
    required this.confidence,
    this.top2,
    this.imageAsset,
    this.imagePath,
    this.allowGuideSteps = true,
  });

  @override
  State<WasteResultScreen> createState() => _WasteResultScreenState();
}

class _WasteResultScreenState extends State<WasteResultScreen> {
  static const double _threshold = 0.70;

  late String _finalKey;
  late String _finalLabel;
  late WasteCondition _condition;
  String? _selectedPresetId;
  String? _selectedPresetLabel;
  bool _userCorrected = false;
  bool _wrongLabelTracked = false;
  bool _submittingFeedback = false;
  bool get _allowGuideSteps => widget.allowGuideSteps;

  // Dynamic nearest dropoff — resolved async after init.
  DropoffPoint? _nearestPoint;
  double _nearestDistMeters = 0;
  bool _loadingDropoff = true;
  Position? _userPosition;
  Future<void>? _dropoffFuture;
  bool _dropoffRefreshPending = false;

  @override
  void initState() {
    super.initState();
    _finalKey = widget.predictedKey;
    _finalLabel = widget.predictedLabel;
    _condition = const WasteCondition();
    _loadNearestDropoff();
  }

  Future<void> _loadNearestDropoff() {
    final existing = _dropoffFuture;
    if (existing != null) return existing;
    final future = _loadNearestDropoffInternal();
    _dropoffFuture = future;
    future.whenComplete(() {
      if (identical(_dropoffFuture, future)) {
        _dropoffFuture = null;
      }
      if (_dropoffRefreshPending && mounted) {
        _dropoffRefreshPending = false;
        _loadNearestDropoff();
      }
    });
    return future;
  }

  Future<void> _loadNearestDropoffInternal() async {
    try {
      final wasteFilter = _mapWasteKeyToFilter(_finalKey);

      // Filter points that accept this waste type. Fall back to all if none match.
      var candidates = hanoiDropoffPoints
          .where((p) => p.supportedWasteTypes.contains(wasteFilter))
          .toList();
      if (candidates.isEmpty) candidates = List.of(hanoiDropoffPoints);

      // Get GPS (non-blocking: use last-known if current isn't available quickly).
      Position? pos;
      try {
        final perm = await Geolocator.checkPermission();
        if (perm == LocationPermission.always ||
            perm == LocationPermission.whileInUse) {
          pos = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.low,
          ).timeout(const Duration(seconds: 5));
        } else {
          pos = await Geolocator.getLastKnownPosition();
        }
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }

      DropoffPoint nearest;
      double distMeters = 0;

      if (pos != null) {
        final withDist = candidates.map((p) {
          final d = Geolocator.distanceBetween(
            pos!.latitude,
            pos.longitude,
            p.latitude,
            p.longitude,
          );
          return MapEntry(p, d);
        }).toList()..sort((a, b) => a.value.compareTo(b.value));
        nearest = withDist.first.key;
        distMeters = withDist.first.value;
      } else {
        nearest = candidates.first;
      }

      if (!mounted) return;
      setState(() {
        _nearestPoint = nearest;
        _nearestDistMeters = distMeters;
        _userPosition = pos;
        _loadingDropoff = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingDropoff = false);
    }
  }

  // Call this when _finalKey changes (user corrects label).
  void _refreshDropoff() {
    if (_dropoffFuture != null) {
      _dropoffRefreshPending = true;
      return;
    }
    setState(() => _loadingDropoff = true);
    _loadNearestDropoff();
  }

  void _resetPersonalization() {
    setState(() {
      _condition = const WasteCondition();
      _selectedPresetId = null;
      _selectedPresetLabel = null;
    });
  }

  void _applyPreset(WasteGuidePreset preset) {
    setState(() {
      _condition = preset.condition;
      _selectedPresetId = preset.id;
      _selectedPresetLabel = preset.label;
    });
  }

  Future<void> _openPersonalizationSheet() async {
    final next = await _openConditionSheet(context, _finalKey, _condition);
    if (next == null || !mounted) return;
    setState(() {
      _condition = next;
      _selectedPresetId = null;
      _selectedPresetLabel = next.isDefaultAuto ? null : 'Tùy chỉnh thủ công';
    });
  }

  Future<void> _openGuideSteps(BuildContext context, String key) async {
    final guide = guideForKey(key);
    await _showGuideSteps(context, guide);
  }

  Future<void> _openPersonalizedGuideSteps(
    BuildContext context,
    PersonalizedWasteGuide personalized,
  ) async {
    final guide = WasteGuide(
      id: 'guide_${_finalKey}_${_selectedPresetId ?? 'custom'}',
      category: categoryForKey(_finalKey),
      title: personalized.title,
      summary: personalized.summary,
      includes: [personalized.recommendedBin, ...personalized.warnings],
      steps: personalized.steps
          .asMap()
          .entries
          .map(
            (entry) => GuideStep(
              title: entry.value.title,
              body: entry.value.desc,
              points: 1,
              icon: entry.value.icon,
              iconBg: entry.value.iconBg,
              imageAsset:
                  entry.value.imageAsset ??
                  _guideStepImageForKey(_finalKey, entry.key),
            ),
          )
          .toList(),
    );
    await _showGuideSteps(context, guide);
  }

  String? _guideStepImageForKey(String key, int index) {
    const generated = 'assets/images/guide_steps';
    const plasticSteps = [
      '$generated/plastic_empty.png',
      '$generated/plastic_rinse.png',
      '$generated/plastic_crush.png',
      '$generated/plastic_recycle.png',
    ];
    const oilSteps = [
      '$generated/oil_no_drain.png',
      '$generated/oil_tight_cap.png',
      '$generated/oil_label.png',
      '$generated/oil_collect.png',
    ];
    const organicSteps = [
      '$generated/organic_separate.png',
      '$generated/organic_drain.png',
      '$generated/organic_tie_bag.png',
      '$generated/organic_collect.png',
    ];
    const paperSteps = [
      '$generated/paper_separate_dry.png',
      '$generated/paper_clean_stack.png',
      '$generated/paper_flatten.png',
      '$generated/paper_bundle.png',
      '$generated/paper_recycle.png',
    ];
    const metalSteps = [
      '$generated/metal_clean.png',
      '$generated/metal_clean.png',
      '$generated/metal_crush.png',
      '$generated/metal_wrap_sharp.png',
      '$generated/metal_recycle.png',
    ];
    const hazardousSteps = [
      '$generated/hazard_separate.png',
      '$generated/hazard_no_break.png',
      '$generated/hazard_pack.png',
      '$generated/hazard_label.png',
      '$generated/hazard_store.png',
      '$generated/hazard_collect.png',
    ];
    const batterySteps = [
      '$generated/battery_upright.png',
      '$generated/battery_tape.png',
      '$generated/battery_leak_check.png',
      '$generated/battery_tray.png',
      '$generated/battery_collect.png',
    ];
    const rubberSteps = [
      '$generated/tire_ground.png',
      '$generated/tire_drain.png',
      '$generated/tire_stack.png',
      '$generated/tire_stack.png',
      '$generated/tire_collect.png',
    ];

    switch (key) {
      case 'plastic':
        if (_condition.materialHint == 'oil_container') {
          return oilSteps[index % oilSteps.length];
        }
        return plasticSteps[index % plasticSteps.length];
      case 'organic':
        return organicSteps[index % organicSteps.length];
      case 'paper_carton':
        return paperSteps[index % paperSteps.length];
      case 'metal':
        return metalSteps[index % metalSteps.length];
      case 'hazardous':
        if (_condition.materialHint == 'vehicle_battery') {
          return batterySteps[index % batterySteps.length];
        }
        if (_condition.materialHint == 'used_oil' ||
            _condition.materialHint == 'oil_filter') {
          return oilSteps[index % oilSteps.length];
        }
        return hazardousSteps[index % hazardousSteps.length];
      case 'rubber_tire':
        if (_condition.materialHint == 'contaminated_rubber') {
          return hazardousSteps[index % hazardousSteps.length];
        }
        return rubberSteps[index % rubberSteps.length];
      default:
        return null;
    }
  }

  Future<void> _showGuideSteps(BuildContext context, WasteGuide guide) async {
    await showDialog(
      context: context,
      barrierDismissible: true,
      // Modal tự vẽ overlay 50%, nên barrierColor để trong suốt.
      barrierColor: Colors.transparent,
      builder: (_) {
        return GuideStepsModal(
          guide: guide,
          onFinish: (earned) async {
            final (awarded, total) = await PointsService.instance
                .awardForGuideCompletion(
                  guideId: guide.id,
                  points: earned,
                  title: 'Hoàn thành: ${guide.title}',
                );

            unawaited(
              RewardsFirestoreService.instance.onKnowledgeArticleCompleted(),
            );
            if (_finalKey == 'hazardous') {
              unawaited(RewardsFirestoreService.instance.onHazardousDisposed());
            }

            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Hoàn thành! +$awarded điểm - Tổng: $total'),
              ),
            );

            // Tự động đóng modal và quay về Trang chủ sau khi cộng điểm.
            // (HomeScreen sẽ tự reload điểm nhờ Navigator.push(...).then/_load)
            Navigator.of(context).pop(); // close guide modal
            await Future.delayed(const Duration(milliseconds: 200));
            if (!mounted) return;
            Navigator.of(context).popUntil((route) => route.isFirst);
          },
        );
      },
    );
  }

  Future<void> _openDropoffOnMaps() async {
    final initialWasteType = _mapWasteKeyToFilter(_finalKey);
    final p = _nearestPoint;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MapScreen(
          title: 'Điểm thu gom gần bạn',
          source: 'result',
          scanId: _finalKey,
          initialWasteType: initialWasteType,
          initialLatLng: p != null ? LatLng(p.latitude, p.longitude) : null,
          highlightNearest: true,
          autoOpenNearestIfSingleResult: true,
        ),
      ),
    );
  }

  String _mapWasteKeyToFilter(String key) {
    switch (key) {
      case 'organic':
        return 'organic';
      case 'hazardous':
        return 'hazardous';
      case 'plastic':
      case 'paper_carton':
      case 'metal':
      case 'rubber_tire':
      default:
        return 'recyclable';
    }
  }

  void _trackWrongLabelFeedback() {
    if (_wrongLabelTracked) return;
    _wrongLabelTracked = true;
    unawaited(RewardsFirestoreService.instance.onWrongLabelFeedbackSubmitted());
  }

  void _applyCorrectedLabel(String key, String label) {
    setState(() {
      _finalKey = key;
      _finalLabel = label;
      _condition = const WasteCondition();
      _selectedPresetId = null;
      _selectedPresetLabel = null;
      _userCorrected = key != widget.predictedKey;
    });
    _refreshDropoff();
  }

  Future<void> _openFeedbackSheet() async {
    final selectedIndex = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _LabelFeedbackSheet(
        currentKey: _finalKey,
        topCandidates: widget.top2,
      ),
    );

    if (selectedIndex == null || !mounted) return;
    final correctedKey = GarbageClassifier.keys[selectedIndex];
    final correctedLabel = GarbageClassifier.labelsVi[selectedIndex];

    setState(() => _submittingFeedback = true);
    try {
      await RewardsFirestoreService.instance.submitLabelFeedback(
        predictedKey: widget.predictedKey,
        predictedLabel: widget.predictedLabel,
        correctedKey: correctedKey,
        correctedLabel: correctedLabel,
        confidence: widget.confidence,
        topCandidates: widget.top2,
        imagePath: widget.imagePath,
        imageAsset: widget.imageAsset,
      );
      if (!mounted) return;
      _wrongLabelTracked = true;
      _applyCorrectedLabel(correctedKey, correctedLabel);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã gửi phản hồi. Cảm ơn bạn đã sửa nhãn.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Không thể gửi phản hồi: $e')));
    } finally {
      if (mounted) setState(() => _submittingFeedback = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = wasteInfoForKey(_finalKey);
    final quickGuide = quickGuideForKey(_finalKey);
    final presets = presetsForKey(_finalKey);
    final personalized = personalizedGuideFor(
      _finalKey,
      _condition,
      presetLabel: _selectedPresetLabel,
    );
    final hasPersonalization =
        _selectedPresetId != null || !_condition.isDefaultAuto;
    final confPct = (widget.confidence * 100).round();
    final uncertain = widget.confidence < _threshold;

    // Đồng bộ theme với toàn dự án (UTC purple + surface sáng).
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final primary = const Color(0xFF2D1676); // UTC purple

    final bg = theme.scaffoldBackgroundColor;
    final surface = scheme.surface;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.08);

    final heroImage = _buildHeroImage();

    final guide = guideForKey(_finalKey);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Kết quả & Tinh chỉnh',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_horiz_rounded),
            onPressed: () {},
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hero image card + nhãn đè lên ảnh (solid, không transparent)
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: heroImage,
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: _SolidPill(
                    icon: Icons.verified_rounded,
                    text: 'Độ tin cậy $confPct%',
                    background: const Color(0xFF2D1676),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: _SolidPill(
                    text: _binLabel(_finalKey),
                    background: _binColor(_finalKey),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _submittingFeedback ? null : _openFeedbackSheet,
                icon: _submittingFeedback
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.feedback_outlined),
                label: Text(
                  _submittingFeedback
                      ? 'Đang gửi phản hồi...'
                      : 'Ảnh bị nhận sai? Gửi phản hồi',
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Fallback nếu không chắc
            if (uncertain && (widget.top2?.isNotEmpty ?? false)) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.amber.withValues(alpha: 0.10)
                      : const Color(0xFFFFF8E1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark
                        ? Colors.amber.withValues(alpha: 0.25)
                        : const Color(0xFFFFECB3),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.18 : 0.06,
                      ),
                      blurRadius: 18,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.help_outline_rounded),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Mình chưa chắc kết quả. Bạn chọn đúng loại giúp mình nhé:',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: widget.top2!.map((e) {
                        final idx = e.key;
                        final key = GarbageClassifier.keys[idx];
                        final label = GarbageClassifier.labelsVi[idx];
                        final pct = (e.value * 100).round();
                        return OutlinedButton(
                          onPressed: () => _applyCorrectedLabel(key, label),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: isDark
                                ? Colors.white
                                : Colors.black,
                            side: BorderSide(color: border),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            '$label ($pct%)',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton.icon(
                        onPressed: _submittingFeedback
                            ? null
                            : _openFeedbackSheet,
                        icon: const Icon(Icons.list_alt_rounded),
                        label: const Text('Chọn nhãn khác và gửi phản hồi'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Gợi ý: vật thể nên chiếm ~60% khung hình, đủ sáng, ảnh không bị mờ.',
                      style: TextStyle(
                        color: isDark
                            ? Colors.white70
                            : Colors.black.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Chips
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: info.chips
                  .map((t) => _PillChip(text: t, isDark: isDark))
                  .toList(),
            ),

            const SizedBox(height: 18),

            _SectionTitle(
              icon: Icons.task_alt,
              title: 'Hướng dẫn xử lý',
              color: primary,
            ),
            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.06),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              hasPersonalization
                                  ? personalized.title
                                  : guide.title,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              hasPersonalization
                                  ? personalized.summary
                                  : guide.summary,
                              style: TextStyle(
                                color: isDark
                                    ? Colors.white70
                                    : Colors.black.withValues(alpha: 0.75),
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (hasPersonalization)
                        TextButton(
                          onPressed: _resetPersonalization,
                          child: const Text('Đặt lại'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Chọn vật phẩm gần đúng',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (presets.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: presets.map((preset) {
                        return _PresetChip(
                          label: preset.label,
                          subtitle: preset.subtitle,
                          selected: _selectedPresetId == preset.id,
                          isDark: isDark,
                          onTap: () => _applyPreset(preset),
                        );
                      }).toList(),
                    )
                  else
                    _QuickGuideCard(
                      lines: quickGuide,
                      primary: primary,
                      isDark: isDark,
                    ),
                  const SizedBox(height: 12),
                  if (_allowGuideSteps)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _openPersonalizationSheet,
                            icon: const Icon(Icons.tune_rounded),
                            label: const Text('Tùy chỉnh chi tiết'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => hasPersonalization
                                ? _openPersonalizedGuideSteps(
                                    context,
                                    personalized,
                                  )
                                : _openGuideSteps(context, _finalKey),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(
                              hasPersonalization
                                  ? 'Các bước ${personalized.steps.length}'
                                  : 'Quy trình ${guide.steps.length} bước',
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: isDark ? 0.10 : 0.06),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: primary.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Text(
                        'Quét vật phẩm để xem quy trình chi tiết và nhận điểm.',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (hasPersonalization) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: isDark ? 0.10 : 0.06),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: primary.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Text(
                        'Nên bỏ vào: ${personalized.recommendedBin}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                    ),
                    if (personalized.warnings.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      ...personalized.warnings.map(
                        (warning) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 2),
                                child: Icon(
                                  Icons.warning_amber_rounded,
                                  size: 18,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  warning,
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.white70
                                        : Colors.black87,
                                    height: 1.35,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    ...personalized.steps.asMap().entries.map((entry) {
                      final index = entry.key;
                      final step = entry.value;
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: index == personalized.steps.length - 1
                              ? 0
                              : 10,
                        ),
                        child: _InstructionCard(
                          title: step.title,
                          desc: step.desc,
                          icon: step.icon,
                          iconBg: step.iconBg,
                          primary: primary,
                          isDark: isDark,
                        ),
                      );
                    }),
                  ] else ...[
                    _QuickGuideCard(
                      lines: quickGuide,
                      primary: primary,
                      isDark: isDark,
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 8),

            if (false) ...[
              _SectionTitle(
                icon: Icons.flash_on_rounded,
                title: 'Hướng dẫn nhanh',
                color: primary,
              ),
              const SizedBox(height: 10),
              _QuickGuideCard(
                lines: quickGuide,
                primary: primary,
                isDark: isDark,
              ),

              const SizedBox(height: 18),

              _SectionTitle(
                icon: Icons.tune_rounded,
                title: 'Cá nhân hóa',
                color: primary,
              ),
              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.18 : 0.06,
                      ),
                      blurRadius: 18,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      personalized.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      personalized.summary,
                      style: TextStyle(
                        color: isDark
                            ? Colors.white70
                            : Colors.black.withValues(alpha: 0.75),
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (presets.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: presets.map((preset) {
                          return _PresetChip(
                            label: preset.label,
                            subtitle: preset.subtitle,
                            selected: _selectedPresetId == preset.id,
                            isDark: isDark,
                            onTap: () => _applyPreset(preset),
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _openPersonalizationSheet,
                            icon: const Icon(Icons.auto_fix_high_rounded),
                            label: Text(
                              hasPersonalization
                                  ? 'Tinh chỉnh lại'
                                  : 'Tinh chỉnh hướng dẫn',
                            ),
                          ),
                        ),
                        if (hasPersonalization) ...[
                          const SizedBox(width: 10),
                          TextButton(
                            onPressed: _resetPersonalization,
                            child: const Text('Đặt lại'),
                          ),
                        ],
                      ],
                    ),
                    if (hasPersonalization) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: primary.withValues(
                            alpha: isDark ? 0.10 : 0.06,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: primary.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Text(
                          'Nên bỏ vào: ${personalized.recommendedBin}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                        ),
                      ),
                      if (personalized.warnings.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        ...personalized.warnings.map(
                          (warning) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 2),
                                  child: Icon(
                                    Icons.warning_amber_rounded,
                                    size: 18,
                                    color: Color(0xFFB45309),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    warning,
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.white70
                                          : Colors.black87,
                                      height: 1.35,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      ...personalized.steps.asMap().entries.map((entry) {
                        final index = entry.key;
                        final step = entry.value;
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: index == personalized.steps.length - 1
                                ? 0
                                : 10,
                          ),
                          child: _InstructionCard(
                            title: step.title,
                            desc: step.desc,
                            icon: step.icon,
                            iconBg: step.iconBg,
                            primary: primary,
                            isDark: isDark,
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Hướng dẫn thu gom (phiên bản production: hướng dẫn chung theo nhóm, không tuỳ chỉnh)
              _SectionTitle(
                icon: Icons.task_alt,
                title: 'Quy trình chuẩn',
                color: primary,
              ),
              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.18 : 0.06,
                      ),
                      blurRadius: 18,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      guide.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      guide.summary,
                      style: TextStyle(
                        color: isDark
                            ? Colors.white70
                            : Colors.black.withValues(alpha: 0.75),
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: guide.includes
                          .map((t) => _PillChip(text: t, isDark: isDark))
                          .toList(),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => _openGuideSteps(context, _finalKey),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text('Xử lý (${guide.steps.length} bước)'),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),
            ],

            // Điểm thu gom gần nhất — mini map preview
            _MiniMapDropoffCard(
              loading: _loadingDropoff,
              point: _nearestPoint,
              distanceMeters: _nearestDistMeters,
              userPosition: _userPosition,
              wasteFilter: _mapWasteKeyToFilter(_finalKey),
              isDark: isDark,
              surface: surface,
              border: border,
              primary: primary,
              onOpenFullMap: _openDropoffOnMaps,
            ),

            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text(
                  'Quét vật phẩm khác',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<WasteCondition?> _openConditionSheet(
    BuildContext context,
    String key,
    WasteCondition current,
  ) {
    return showModalBottomSheet<WasteCondition>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ConditionSheet(groupKey: key, initial: current),
    );
  }

  Widget _buildHeroImage() {
    // ưu tiên ảnh file
    if (widget.imagePath != null && widget.imagePath!.isNotEmpty) {
      final f = File(widget.imagePath!);
      if (f.existsSync()) {
        return Image.file(
          f,
          height: 280,
          width: double.infinity,
          fit: BoxFit.cover,
        );
      }
    }

    // fallback asset
    final asset = (widget.imageAsset != null && widget.imageAsset!.isNotEmpty)
        ? widget.imageAsset!
        : _heroAssetForKey(_finalKey);

    return Image.asset(
      asset,
      height: 280,
      width: double.infinity,
      fit: BoxFit.cover,
    );
  }

  String _heroAssetForKey(String key) {
    switch (key) {
      case 'organic':
        return 'assets/images/organic_step1.png';
      case 'paper_carton':
        return 'assets/images/paper_step1.png';
      case 'metal':
        return 'assets/images/metal_glass_step1.png';
      case 'hazardous':
        return 'assets/images/hazardous_step1.png';
      case 'rubber_tire':
        return 'assets/images/rubber_tire_hero.png';
      case 'plastic':
      default:
        return 'assets/images/demo_bottle.webp';
    }
  }
}

class _MiniMapDropoffCard extends StatefulWidget {
  final bool loading;
  final DropoffPoint? point;
  final double distanceMeters;
  final Position? userPosition;
  final String wasteFilter;
  final bool isDark;
  final Color surface;
  final Color border;
  final Color primary;
  final VoidCallback onOpenFullMap;

  const _MiniMapDropoffCard({
    required this.loading,
    required this.point,
    required this.distanceMeters,
    required this.userPosition,
    required this.wasteFilter,
    required this.isDark,
    required this.surface,
    required this.border,
    required this.primary,
    required this.onOpenFullMap,
  });

  @override
  State<_MiniMapDropoffCard> createState() => _MiniMapDropoffCardState();
}

class _MiniMapDropoffCardState extends State<_MiniMapDropoffCard> {
  Future<void> _openGoogleMaps() async {
    final p = widget.point;
    if (p == null) return;
    final u = widget.userPosition;
    final origin = u != null ? '&origin=${u.latitude},${u.longitude}' : '';
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${p.latitude},${p.longitude}$origin',
    );
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      await launchUrl(uri, mode: LaunchMode.platformDefault);
    }
  }

  String _distLabel() {
    final d = widget.distanceMeters;
    if (d <= 0) return '';
    if (d < 1000) return '${d.round()} m';
    return '${(d / 1000).toStringAsFixed(1)} km';
  }

  String _wasteLabel() {
    switch (widget.wasteFilter) {
      case 'hazardous':
        return 'Rác nguy hại';
      case 'organic':
        return 'Rác hữu cơ';
      case 'battery_electronic':
        return 'Pin / điện tử';
      default:
        return 'Rác tái chế';
    }
  }

  String _coordinateLabel() {
    final p = widget.point;
    if (p == null) return '';
    return '${p.latitude.toStringAsFixed(4)}, ${p.longitude.toStringAsFixed(4)}';
  }

  @override
  Widget build(BuildContext context) {
    final subText = widget.isDark
        ? Colors.white70
        : Colors.black.withValues(alpha: 0.68);
    final p = widget.point;

    return Container(
      decoration: BoxDecoration(
        color: widget.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: widget.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: widget.isDark ? 0.18 : 0.06),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              children: [
                Icon(Icons.place_rounded, color: widget.primary, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Điểm thu gom gần bạn',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: widget.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _wasteLabel(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF2D1676),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Loading / Empty / Mini Map ───────────────────────────────────
          if (widget.loading)
            Container(
              height: 170,
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              decoration: BoxDecoration(
                color: widget.isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : const Color(0xFFF0EFF6),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Đang tìm điểm gần nhất…',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: subText,
                    ),
                  ),
                ],
              ),
            )
          else if (p == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Text(
                'Không tìm thấy điểm thu gom phù hợp.',
                style: TextStyle(color: subText, fontWeight: FontWeight.w600),
              ),
            )
          else ...[
            // ── Mini Map ─────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  height: 178,
                  child: Stack(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFEAF2FF), Color(0xFFF2EFFA)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          border: Border.all(color: widget.border),
                        ),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _StaticMapPreviewPainter(
                                  lineColor: widget.primary.withValues(
                                    alpha: 0.14,
                                  ),
                                  roadColor: Colors.white.withValues(
                                    alpha: 0.72,
                                  ),
                                ),
                              ),
                            ),
                            Center(
                              child: Container(
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                  color: widget.primary,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: widget.primary.withValues(
                                        alpha: 0.28,
                                      ),
                                      blurRadius: 18,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.place_rounded,
                                  color: Colors.white,
                                  size: 34,
                                ),
                              ),
                            ),
                            Positioned(
                              left: 10,
                              right: 10,
                              bottom: 10,
                              child: Text(
                                _coordinateLabel(),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.black.withValues(alpha: 0.58),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Toàn bộ map tap → mở Google Maps
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: _openGoogleMaps,
                        ),
                      ),
                      // Chip "Google Maps" góc trên phải
                      Positioned(
                        top: 8,
                        right: 8,
                        child: GestureDetector(
                          onTap: _openGoogleMaps,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.open_in_new_rounded,
                                  size: 12,
                                  color: Color(0xFF2D1676),
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Google Maps',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF2D1676),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Badge khoảng cách góc dưới trái
                      if (_distLabel().isNotEmpty)
                        Positioned(
                          bottom: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: widget.primary,
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.22),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.straighten_rounded,
                                  size: 12,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _distLabel(),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Thông tin điểm ───────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 14,
                        color: subText,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          p.address,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: subText,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (p.hours.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 14,
                          color: subText,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            p.hours,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: subText,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (p.acceptsNote.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.recycling_rounded, size: 14, color: subText),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            p.acceptsNote,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: subText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // ── Nút hành động ────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: ElevatedButton.icon(
                      onPressed: _openGoogleMaps,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                      icon: const Icon(Icons.directions_rounded, size: 18),
                      label: const Text(
                        'Mở Google Maps',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      onPressed: widget.onOpenFullMap,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: widget.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                      icon: const Icon(Icons.map_rounded, size: 16),
                      label: const Text(
                        'Tất cả',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StaticMapPreviewPainter extends CustomPainter {
  final Color lineColor;
  final Color roadColor;

  const _StaticMapPreviewPainter({
    required this.lineColor,
    required this.roadColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 34) {
      canvas.drawLine(Offset(x, 0), Offset(x + 48, size.height), gridPaint);
    }
    for (var y = 0.0; y < size.height; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 18), gridPaint);
    }

    final roadPaint = Paint()
      ..color = roadColor
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(-20, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.34,
        size.height * 0.54,
        size.width * 0.52,
        size.height * 0.62,
      )
      ..quadraticBezierTo(
        size.width * 0.76,
        size.height * 0.76,
        size.width + 20,
        size.height * 0.48,
      );
    canvas.drawPath(path, roadPaint);

    final crossRoadPaint = Paint()
      ..color = roadColor.withValues(alpha: 0.74)
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final crossPath = Path()
      ..moveTo(size.width * 0.16, -10)
      ..quadraticBezierTo(
        size.width * 0.42,
        size.height * 0.32,
        size.width * 0.36,
        size.height + 10,
      );
    canvas.drawPath(crossPath, crossRoadPaint);
  }

  @override
  bool shouldRepaint(covariant _StaticMapPreviewPainter oldDelegate) {
    return oldDelegate.lineColor != lineColor ||
        oldDelegate.roadColor != roadColor;
  }
}

class _SolidPill extends StatelessWidget {
  final IconData? icon;
  final String text;
  final Color background;

  const _SolidPill({required this.text, required this.background, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 6),
          ],
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _PillChip extends StatelessWidget {
  final String text;
  final bool isDark;
  const _PillChip({required this.text, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final border = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE7E1F4);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0x33162A16) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: isDark ? Colors.white70 : Colors.black87,
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  final String label;
  final String subtitle;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _PresetChip({
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = const Color(0xFF2D1676);
    final border = selected
        ? primary.withValues(alpha: 0.30)
        : (isDark
              ? Colors.white.withValues(alpha: 0.10)
              : const Color(0xFFE7E1F4));
    final background = selected
        ? primary.withValues(alpha: isDark ? 0.14 : 0.08)
        : (isDark ? const Color(0x33162A16) : Colors.white);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 156,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                height: 1.3,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white60 : Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LabelFeedbackSheet extends StatefulWidget {
  final String currentKey;
  final List<MapEntry<int, double>>? topCandidates;

  const _LabelFeedbackSheet({
    required this.currentKey,
    required this.topCandidates,
  });

  @override
  State<_LabelFeedbackSheet> createState() => _LabelFeedbackSheetState();
}

class _LabelFeedbackSheetState extends State<_LabelFeedbackSheet> {
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    final idx = GarbageClassifier.keys.indexOf(widget.currentKey);
    _selectedIndex = idx < 0 ? 0 : idx;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final topMap = <int, double>{
      for (final e in widget.topCandidates ?? const <MapEntry<int, double>>[])
        e.key: e.value,
    };

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(12),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.86,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : const Color(0xFFE7E1F4),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 10, 8),
              child: Row(
                children: [
                  const Icon(Icons.feedback_outlined, color: Color(0xFF2D1676)),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Chọn nhãn đúng',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
              child: Text(
                'Nếu ảnh bị nhận sai, chọn nhãn chính xác bên dưới rồi gửi phản hồi để cải thiện model.',
                style: TextStyle(
                  height: 1.35,
                  color: isDark
                      ? Colors.white70
                      : Colors.black.withValues(alpha: 0.68),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                itemCount: GarbageClassifier.keys.length,
                separatorBuilder: (_, __) => const SizedBox(height: 4),
                itemBuilder: (context, index) {
                  final label = GarbageClassifier.labelsVi[index];
                  final isSelected = _selectedIndex == index;
                  final pct = topMap[index] == null
                      ? null
                      : (topMap[index]! * 100).round();
                  return RadioListTile<int>(
                    value: index,
                    groupValue: _selectedIndex,
                    onChanged: (value) {
                      if (value != null) setState(() => _selectedIndex = value);
                    },
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    tileColor: isSelected
                        ? const Color(
                            0xFF2D1676,
                          ).withValues(alpha: isDark ? 0.18 : 0.08)
                        : Colors.transparent,
                    title: Text(
                      label,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: pct == null
                        ? null
                        : Text('Model phân vân: $pct%'),
                    secondary: Icon(
                      _iconForWasteKey(GarbageClassifier.keys[index]),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pop(context, _selectedIndex),
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('Gửi phản hồi'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2D1676),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(fontWeight: FontWeight.w900),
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

/// Nhãn thùng rác theo hệ thống 3 nhóm của Việt Nam.
/// • HỮU CƠ  → thùng xanh lá
/// • TÁI CHẾ → thùng xanh dương / vàng
/// • NGUY HẠI → thùng đỏ
String _binLabel(String key) {
  switch (key) {
    case 'organic':
      return 'HỮU CƠ';
    case 'hazardous':
      return 'NGUY HẠI';
    default: // plastic, paper_carton, metal, rubber_tire
      return 'TÁI CHẾ';
  }
}

Color _binColor(String key) {
  switch (key) {
    case 'organic':
      return const Color(0xFF2E7D32); // xanh lá đậm
    case 'hazardous':
      return const Color(0xFFEF4444); // đỏ
    default: // recyclable group
      return const Color(0xFF2D1676); // tím ECOSort
  }
}

IconData _iconForWasteKey(String key) {
  switch (key) {
    case 'hazardous':
      return Icons.warning_amber_rounded;
    case 'metal':
      return Icons.settings_rounded;
    case 'organic':
      return Icons.eco_rounded;
    case 'paper_carton':
      return Icons.article_rounded;
    case 'plastic':
      return Icons.local_drink_rounded;
    case 'rubber_tire':
      return Icons.radio_button_unchecked_rounded;
    default:
      return Icons.recycling_rounded;
  }
}

// Icons cho phần "Hướng dẫn" ở chế độ "Chung" để tránh đơn điệu.
IconData _quickIconFor(String key, int idx) {
  switch (key) {
    case 'hazardous':
      return [
        Icons.pan_tool_alt_outlined,
        Icons.label_important_outline,
        Icons.location_on_outlined,
      ][idx.clamp(0, 2)];
    case 'organic':
      return [
        Icons.layers_outlined,
        Icons.water_drop_outlined,
        Icons.delete_outline,
      ][idx.clamp(0, 2)];
    case 'paper_carton':
      return [
        Icons.article_outlined,
        Icons.unfold_more_rounded,
        Icons.inventory_2_outlined,
      ][idx.clamp(0, 2)];
    case 'metal':
      return [
        Icons.wash_outlined,
        Icons.warning_amber_rounded,
        Icons.recycling_outlined,
      ][idx.clamp(0, 2)];
    case 'plastic':
      return [
        Icons.cleaning_services_outlined,
        Icons.air_outlined,
        Icons.recycling_outlined,
      ][idx.clamp(0, 2)];
    case 'rubber_tire':
    default:
      return [
        Icons.tire_repair_outlined,
        Icons.inventory_2_outlined,
        Icons.location_on_outlined,
      ][idx.clamp(0, 2)];
  }
}

Color _quickIconBgFor(String key, int idx, Color primary, bool isDark) {
  // Nền icon nhẹ, đồng bộ xanh neon nhưng vẫn phân biệt theo bước.
  final base = primary.withValues(alpha: isDark ? 0.22 : 0.12);
  if (key == 'hazardous') {
    // Cảnh báo rõ hơn.
    return const Color(0xFFFFF1F1);
  }
  // tạo khác biệt nhẹ theo index
  if (idx % 3 == 1) return base.withValues(alpha: 0.85);
  if (idx % 3 == 2) return base.withValues(alpha: 0.70);
  return base;
}

class _InstructionCard extends StatelessWidget {
  final String title;
  final String desc;
  final IconData icon;
  final Color iconBg;

  final Color primary;
  final bool isDark;

  const _InstructionCard({
    required this.title,
    required this.desc,
    required this.icon,
    required this.iconBg,
    required this.primary,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final border = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE7E1F4);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0x33162A16) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: primary.withValues(alpha: 0.20)),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: isDark ? Colors.white : Colors.black87),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                if (desc.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    desc,
                    style: TextStyle(
                      color: isDark ? Colors.white70 : Colors.black54,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  const _SectionTitle({
    required this.icon,
    required this.title,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _GuideToggle extends StatelessWidget {
  final bool value; // true = chi tiết
  final ValueChanged<bool> onChanged;
  final Color primary;
  final bool isDark;
  final bool lockDetailed;

  const _GuideToggle({
    required this.value,
    required this.onChanged,
    required this.primary,
    required this.isDark,
    this.lockDetailed = false,
  });

  @override
  Widget build(BuildContext context) {
    // Toggle dạng pill nhỏ, bám style res_screens.
    final border = (isDark ? Colors.white : Colors.black).withValues(
      alpha: 0.10,
    );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0x33162A16) : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TogglePill(
            text: 'Nhanh',
            selected: !value,
            primary: primary,
            isDark: isDark,
            disabled: lockDetailed,
            onTap: () => onChanged(false),
          ),
          const SizedBox(width: 6),
          _TogglePill(
            text: 'Chi tiết',
            selected: value,
            primary: primary,
            isDark: isDark,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

class _TogglePill extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;
  final Color primary;
  final bool isDark;
  final bool disabled;

  const _TogglePill({
    required this.text,
    required this.selected,
    required this.onTap,
    required this.primary,
    required this.isDark,
    this.disabled = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: disabled ? null : onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? primary : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 12,
            color: disabled
                ? (isDark ? Colors.white30 : Colors.black26)
                : (selected
                      ? Colors.black
                      : (isDark ? Colors.white70 : Colors.black54)),
          ),
        ),
      ),
    );
  }
}

class _QuickGuideCard extends StatelessWidget {
  final List<String> lines;
  final Color primary;
  final bool isDark;
  const _QuickGuideCard({
    required this.lines,
    required this.primary,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final border = primary.withValues(alpha: isDark ? 0.20 : 0.18);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: isDark ? 0.03 : 0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          for (int i = 0; i < lines.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: primary.withValues(alpha: 0.22)),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      color: primary,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    lines[i],
                    style: TextStyle(
                      height: 1.35,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
            if (i != lines.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _TapCard extends StatelessWidget {
  final Widget child;
  final Color border;
  final Color surface;
  final VoidCallback onTap;

  const _TapCard({
    required this.child,
    required this.border,
    required this.surface,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: border),
        ),
        child: child,
      ),
    );
  }
}

class _ConditionSheet extends StatefulWidget {
  final String groupKey;
  final WasteCondition initial;
  const _ConditionSheet({required this.groupKey, required this.initial});

  @override
  State<_ConditionSheet> createState() => _ConditionSheetState();
}

class _ConditionSheetState extends State<_ConditionSheet> {
  late WasteCondition _c;

  @override
  void initState() {
    super.initState();
    _c = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primary = Color(0xFF2D1676);
    final bg = isDark ? const Color(0xFF0A160A) : const Color(0xFFFAFAFC);
    final surface = isDark ? const Color(0xFF162A16) : Colors.white;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE7E1F4);

    Widget field({required String label, required Widget child}) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white54 : Colors.black54,
              ),
            ),
          ),
          child,
        ],
      );
    }

    InputDecoration deco() => InputDecoration(
      isDense: true,
      filled: true,
      fillColor: isDark
          ? surface.withValues(alpha: 0.70)
          : const Color(0xFFF2F4F2),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: primary.withValues(alpha: 0.70),
          width: 1.2,
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );

    final maxH = MediaQuery.of(context).size.height * 0.80;

    return Container(
      height: maxH,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 46,
            height: 5,
            decoration: BoxDecoration(
              color: border,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(Icons.tune, color: primary),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Tùy chỉnh',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _c = const WasteCondition()),
                  child: const Text('Đặt lại'),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                children: [
                  if (widget.groupKey == 'plastic') ...[
                    Row(
                      children: [
                        Expanded(
                          child: field(
                            label: 'Độ cứng',
                            child: DropdownButtonFormField<String>(
                              value: _c.form,
                              decoration: deco(),
                              items: const [
                                DropdownMenuItem(
                                  value: 'auto',
                                  child: Text('Chung'),
                                ),
                                DropdownMenuItem(
                                  value: 'soft',
                                  child: Text('Mềm'),
                                ),
                                DropdownMenuItem(
                                  value: 'hard',
                                  child: Text('Cứng'),
                                ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _c = _c.copyWith(form: v)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: field(
                            label: 'Độ sạch',
                            child: DropdownButtonFormField<String>(
                              value: _c.cleanliness,
                              decoration: deco(),
                              items: const [
                                DropdownMenuItem(
                                  value: 'auto',
                                  child: Text('Chung'),
                                ),
                                DropdownMenuItem(
                                  value: 'dirty',
                                  child: Text('Bẩn'),
                                ),
                                DropdownMenuItem(
                                  value: 'clean',
                                  child: Text('Sạch'),
                                ),
                              ],
                              onChanged: (v) => setState(
                                () => _c = _c.copyWith(cleanliness: v),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_c.form == 'hard')
                      field(
                        label: 'Có thể ép gọn',
                        child: DropdownButtonFormField<String>(
                          value: _c.compressible,
                          decoration: deco(),
                          items: const [
                            DropdownMenuItem(
                              value: 'auto',
                              child: Text('Chung'),
                            ),
                            DropdownMenuItem(
                              value: 'yes',
                              child: Text('Ép được'),
                            ),
                            DropdownMenuItem(
                              value: 'no',
                              child: Text('Không ép được'),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _c = _c.copyWith(compressible: v)),
                        ),
                      ),
                    const SizedBox(height: 12),
                    field(
                      label: 'Loại vật phẩm',
                      child: DropdownButtonFormField<String>(
                        value: _c.materialHint,
                        decoration: deco(),
                        items: const [
                          DropdownMenuItem(value: 'auto', child: Text('Chung')),
                          DropdownMenuItem(
                            value: 'passenger_bottle',
                            child: Text('Chai / ly nhựa'),
                          ),
                          DropdownMenuItem(
                            value: 'parts_packaging',
                            child: Text('Bao bì phụ tùng'),
                          ),
                          DropdownMenuItem(
                            value: 'oil_container',
                            child: Text('Can / chai dầu nhớt'),
                          ),
                          DropdownMenuItem(
                            value: 'body_panel',
                            child: Text('Nhựa xe / ốp nội thất'),
                          ),
                        ],
                        onChanged: (v) =>
                            setState(() => _c = _c.copyWith(materialHint: v)),
                      ),
                    ),
                  ] else if (widget.groupKey == 'paper_carton') ...[
                    Row(
                      children: [
                        Expanded(
                          child: field(
                            label: 'Độ khô',
                            child: DropdownButtonFormField<String>(
                              value: _c.dryness,
                              decoration: deco(),
                              items: const [
                                DropdownMenuItem(
                                  value: 'auto',
                                  child: Text('Chung'),
                                ),
                                DropdownMenuItem(
                                  value: 'dry',
                                  child: Text('Khô'),
                                ),
                                DropdownMenuItem(
                                  value: 'wet',
                                  child: Text('Ẩm/ướt'),
                                ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _c = _c.copyWith(dryness: v)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: field(
                            label: 'Tình trạng',
                            child: DropdownButtonFormField<String>(
                              value: _c.stain,
                              decoration: deco(),
                              items: const [
                                DropdownMenuItem(
                                  value: 'auto',
                                  child: Text('Chung'),
                                ),
                                DropdownMenuItem(
                                  value: 'clean',
                                  child: Text('Sạch'),
                                ),
                                DropdownMenuItem(
                                  value: 'oily',
                                  child: Text('Dính dầu/đồ ăn'),
                                ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _c = _c.copyWith(stain: v)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    field(
                      label: 'Độ dày',
                      child: DropdownButtonFormField<String>(
                        value: _c.thickness,
                        decoration: deco(),
                        items: const [
                          DropdownMenuItem(value: 'auto', child: Text('Chung')),
                          DropdownMenuItem(value: 'thin', child: Text('Mỏng')),
                          DropdownMenuItem(
                            value: 'thick',
                            child: Text('Dày (carton)'),
                          ),
                        ],
                        onChanged: (v) =>
                            setState(() => _c = _c.copyWith(thickness: v)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    field(
                      label: 'Loại giấy / carton',
                      child: DropdownButtonFormField<String>(
                        value: _c.materialHint,
                        decoration: deco(),
                        items: const [
                          DropdownMenuItem(value: 'auto', child: Text('Chung')),
                          DropdownMenuItem(
                            value: 'parts_carton',
                            child: Text('Thùng carton phụ tùng'),
                          ),
                          DropdownMenuItem(
                            value: 'service_doc',
                            child: Text('Giấy tờ / vé xe'),
                          ),
                          DropdownMenuItem(
                            value: 'oily_paper',
                            child: Text('Giấy dính dầu'),
                          ),
                        ],
                        onChanged: (v) =>
                            setState(() => _c = _c.copyWith(materialHint: v)),
                      ),
                    ),
                  ] else if (widget.groupKey == 'metal') ...[
                    Row(
                      children: [
                        Expanded(
                          child: field(
                            label: 'Tình trạng',
                            child: DropdownButtonFormField<String>(
                              value: _c.intactness,
                              decoration: deco(),
                              items: const [
                                DropdownMenuItem(
                                  value: 'auto',
                                  child: Text('Chung'),
                                ),
                                DropdownMenuItem(
                                  value: 'intact',
                                  child: Text('Nguyên vẹn'),
                                ),
                                DropdownMenuItem(
                                  value: 'broken',
                                  child: Text('Sắc nhọn'),
                                ),
                              ],
                              onChanged: (v) => setState(
                                () => _c = _c.copyWith(intactness: v),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: field(
                            label: 'Loại vật phẩm',
                            child: DropdownButtonFormField<String>(
                              value: _c.materialHint,
                              decoration: deco(),
                              items: const [
                                DropdownMenuItem(
                                  value: 'auto',
                                  child: Text('Chung'),
                                ),
                                DropdownMenuItem(
                                  value: 'beverage_can',
                                  child: Text('Lon / hộp kim loại'),
                                ),
                                DropdownMenuItem(
                                  value: 'engine_part',
                                  child: Text('Chi tiết máy / phanh'),
                                ),
                                DropdownMenuItem(
                                  value: 'fastener',
                                  child: Text('Bu lông / ốc vít / vòng bi'),
                                ),
                              ],
                              onChanged: (v) => setState(
                                () => _c = _c.copyWith(materialHint: v),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else if (widget.groupKey == 'rubber_tire') ...[
                    field(
                      label: 'Loại cao su',
                      child: DropdownButtonFormField<String>(
                        value: _c.materialHint,
                        decoration: deco(),
                        items: const [
                          DropdownMenuItem(value: 'auto', child: Text('Chung')),
                          DropdownMenuItem(
                            value: 'tire',
                            child: Text('Lốp xe'),
                          ),
                          DropdownMenuItem(
                            value: 'inner_tube',
                            child: Text('Săm / ruột xe'),
                          ),
                          DropdownMenuItem(
                            value: 'hose',
                            child: Text('Ống / gioăng cao su'),
                          ),
                          DropdownMenuItem(
                            value: 'belt',
                            child: Text('Dây curoa'),
                          ),
                          DropdownMenuItem(
                            value: 'contaminated_rubber',
                            child: Text('Dính dầu / hóa chất'),
                          ),
                        ],
                        onChanged: (v) =>
                            setState(() => _c = _c.copyWith(materialHint: v)),
                      ),
                    ),
                  ] else if (widget.groupKey == 'organic') ...[
                    Row(
                      children: [
                        Expanded(
                          child: field(
                            label: 'Độ ẩm',
                            child: DropdownButtonFormField<String>(
                              value: _c.wetness,
                              decoration: deco(),
                              items: const [
                                DropdownMenuItem(
                                  value: 'auto',
                                  child: Text('Chung'),
                                ),
                                DropdownMenuItem(
                                  value: 'wet',
                                  child: Text('Ướt'),
                                ),
                                DropdownMenuItem(
                                  value: 'dry',
                                  child: Text('Khô'),
                                ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _c = _c.copyWith(wetness: v)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: field(
                            label: 'Dạng',
                            child: DropdownButtonFormField<String>(
                              value: _c.kind,
                              decoration: deco(),
                              items: const [
                                DropdownMenuItem(
                                  value: 'auto',
                                  child: Text('Chung'),
                                ),
                                DropdownMenuItem(
                                  value: 'food',
                                  child: Text('Thức ăn'),
                                ),
                                DropdownMenuItem(
                                  value: 'yard',
                                  child: Text('Lá/cây'),
                                ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _c = _c.copyWith(kind: v)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    field(
                      label: 'Loại vật phẩm',
                      child: DropdownButtonFormField<String>(
                        value: _c.materialHint,
                        decoration: deco(),
                        items: const [
                          DropdownMenuItem(value: 'auto', child: Text('Chung')),
                          DropdownMenuItem(
                            value: 'passenger_food',
                            child: Text('Đồ ăn thừa'),
                          ),
                          DropdownMenuItem(
                            value: 'fruit_peel',
                            child: Text('Vỏ trái cây / đồ khô'),
                          ),
                          DropdownMenuItem(
                            value: 'station_yard',
                            child: Text('Lá cây / bùn đất'),
                          ),
                          DropdownMenuItem(
                            value: 'contaminated_organic',
                            child: Text('Dính dầu / hóa chất'),
                          ),
                        ],
                        onChanged: (v) =>
                            setState(() => _c = _c.copyWith(materialHint: v)),
                      ),
                    ),
                  ] else if (widget.groupKey == 'hazardous') ...[
                    field(
                      label: 'Tình huống (tuỳ chọn)',
                      child: DropdownButtonFormField<String>(
                        value: _c.hazardType,
                        decoration: deco(),
                        items: const [
                          DropdownMenuItem(value: 'auto', child: Text('Chung')),
                          DropdownMenuItem(
                            value: 'battery',
                            child: Text('Ắc quy / pin xe'),
                          ),
                          DropdownMenuItem(
                            value: 'chemical',
                            child: Text('Dầu nhớt / dung môi'),
                          ),
                          DropdownMenuItem(
                            value: 'oil_filter',
                            child: Text('Lọc dầu / giẻ lau'),
                          ),
                          DropdownMenuItem(
                            value: 'aerosol',
                            child: Text('Bình xịt / bình áp suất'),
                          ),
                          DropdownMenuItem(
                            value: 'sharp_medical',
                            child: Text('Vật sắc nhọn nhiễm bẩn'),
                          ),
                        ],
                        onChanged: (v) {
                          String materialHint = 'auto';
                          if (v == 'battery') materialHint = 'vehicle_battery';
                          if (v == 'chemical') materialHint = 'used_oil';
                          if (v == 'oil_filter') materialHint = 'oil_filter';
                          if (v == 'aerosol') materialHint = 'aerosol_can';
                          setState(
                            () => _c = _c.copyWith(
                              hazardType: v,
                              materialHint: materialHint,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    field(
                      label: 'Rò rỉ',
                      child: DropdownButtonFormField<String>(
                        value: _c.leaking,
                        decoration: deco(),
                        items: const [
                          DropdownMenuItem(value: 'auto', child: Text('Chung')),
                          DropdownMenuItem(
                            value: 'normal',
                            child: Text('Bình thường'),
                          ),
                          DropdownMenuItem(
                            value: 'leaking',
                            child: Text('Có rò rỉ'),
                          ),
                        ],
                        onChanged: (v) =>
                            setState(() => _c = _c.copyWith(leaking: v)),
                      ),
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surface.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
                      child: Text(
                        'Nhóm này hiện chưa cần tinh chỉnh tình trạng. Bạn có thể xem hướng dẫn chi tiết ngay trên màn hình kết quả.',
                        style: TextStyle(
                          color: isDark ? Colors.white70 : Colors.black54,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(color: border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Đóng'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context, _c),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Áp dụng',
                      style: TextStyle(fontWeight: FontWeight.w900),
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
}
