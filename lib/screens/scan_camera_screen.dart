import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';

import '../ml/garbage_classifier.dart';
import '../services/rewards_firestore_service.dart';
import 'crop_screen.dart';
import 'waste_result_screen.dart';

class ScanCameraScreen extends StatefulWidget {
  const ScanCameraScreen({super.key});

  @override
  State<ScanCameraScreen> createState() => _ScanCameraScreenState();
}

class _ScanCameraScreenState extends State<ScanCameraScreen> {
  CameraController? _controller;
  bool _busy = false;
  bool _pickingOrCropping = false;

  bool _flashOn = false;

  // Realtime quality signals (independent of classifier accuracy)
  double _rtLuma = 0; // mean brightness
  double _rtStd = 0; // contrast / texture proxy
  double _rtMotion = 0; // motion / shake proxy (0..~255)
  double _rtEdge = 0; // edge density proxy (0..1)
  String _qualityHint = 'Căn chỉnh rác vào khung';

  // Throttle UI updates
  Timer? _uiTimer;

  // Motion: store previous sparse grid sample
  Uint8List? _prevGrid;
  int _prevGridW = 0;
  int _prevGridH = 0;

  // Capture scoring thresholds (tweak if needed)
  static const double _minLuma = 70;
  static const double _minStd = 18;
  static const double _maxMotion = 22; // lower => stricter (more stable)
  static const double _minEdge = 0.035; // edge density in ROI

  // (Tạm thời) Không chạy model phân loại. Chỉ chụp/xử lý ảnh và hiển thị preview.

  @override
  void initState() {
    super.initState();
    unawaited(GarbageClassifier.instance.load().catchError((_) {}));
    _initCamera();
  }

  Future<void> _initCamera() async {
    final camStatus = await Permission.camera.request();
    if (!camStatus.isGranted) return;

    final cameras = await availableCameras();
    final back = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );

    // cleanup old
    _uiTimer?.cancel();
    try {
      await _controller?.stopImageStream();
    } catch (_) {}
    try {
      await _controller?.dispose();
    } catch (_) {}

    final controller = CameraController(
      back,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    _controller = controller;

    try {
      await controller.initialize();
      if (!mounted) return;

      setState(() {});
      try {
        await controller.setZoomLevel(1.0);
      } catch (_) {}
      try {
        await controller.setFlashMode(FlashMode.off);
      } catch (_) {}

      await Future.delayed(const Duration(milliseconds: 120));
      if (!mounted) return;

      _startQualityStream();
    } catch (e) {
      debugPrint('Camera init error: $e');
      try {
        await controller.dispose();
      } catch (_) {}
      if (mounted) setState(() => _controller = null);
    }
  }

  void _startQualityStream() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;

    // Stream callback: chỉ update biến nội bộ, không setState
    c.startImageStream((image) {
      if (_busy) return;

      final plane = image.planes[0];
      final y = plane.bytes;
      final bpr = plane.bytesPerRow;
      final w = image.width;
      final h = image.height;

      // Define ROI: central square-ish region to guide placement
      final roiW = (w * 0.62).toInt();
      final roiH = (h * 0.62).toInt();
      final x0 = (w - roiW) ~/ 2;
      final y0 = (h - roiH) ~/ 2;

      // Sparse grid sample in ROI (very light)
      const gridW = 64;
      const gridH = 64;
      final gxStep = math.max(1, roiW ~/ gridW);
      final gyStep = math.max(1, roiH ~/ gridH);

      final grid = Uint8List(gridW * gridH);
      int gi = 0;

      double sum = 0;
      double sum2 = 0;

      for (int gy = 0; gy < gridH; gy++) {
        final yy = y0 + gy * gyStep;
        final row = yy * bpr;
        for (int gx = 0; gx < gridW; gx++) {
          final xx = x0 + gx * gxStep;
          final v = y[row + xx];
          grid[gi++] = v;
          sum += v;
          sum2 += v * v;
        }
      }

      final n = gridW * gridH;
      final mean = n > 0 ? (sum / n) : 0.0;
      final var_ = n > 0 ? (sum2 / n) - (mean * mean) : 0.0;
      _rtLuma = mean;
      _rtStd = math.sqrt(math.max(0, var_));

      // Motion: mean absolute difference between grids
      if (_prevGrid != null && _prevGridW == gridW && _prevGridH == gridH) {
        double mad = 0;
        final prev = _prevGrid!;
        for (int i = 0; i < n; i++) {
          mad += (grid[i] - prev[i]).abs();
        }
        _rtMotion = mad / n; // ~0..255
      } else {
        _rtMotion = 0;
      }
      _prevGrid = grid;
      _prevGridW = gridW;
      _prevGridH = gridH;

      // Edge density proxy (Sobel-ish using simple gradients on grid)
      int edges = 0;
      for (int gy = 1; gy < gridH - 1; gy++) {
        final row = gy * gridW;
        for (int gx = 1; gx < gridW - 1; gx++) {
          final i = row + gx;
          final dx = (grid[i + 1] - grid[i - 1]).abs();
          final dy = (grid[i + gridW] - grid[i - gridW]).abs();
          final g = dx + dy;
          if (g > 45) edges++;
        }
      }
      final denom = (gridW - 2) * (gridH - 2);
      _rtEdge = denom > 0 ? (edges / denom) : 0.0;
    });

    // UI refresh loop (8–10 fps)
    _uiTimer?.cancel();
    _uiTimer = Timer.periodic(const Duration(milliseconds: 120), (_) {
      if (!mounted) return;

      if (_busy) {
        setState(() => _qualityHint = 'Đang xử lý...');
        return;
      }

      final okLight = _rtLuma >= _minLuma;
      final okTexture = _rtStd >= _minStd;
      final okStable = _rtMotion <= _maxMotion;
      final okEdge = _rtEdge >= _minEdge;

      String hint;
      if (!okLight) {
        hint = 'Thiếu sáng • Bật flash hoặc ra chỗ sáng hơn';
      } else if (!okStable) {
        hint = 'Máy đang rung • Giữ yên 1 giây rồi chụp';
      } else if (!okTexture) {
        hint = 'Ảnh dễ bị mờ • Lại gần hơn, lấy nét rõ';
      } else if (!okEdge) {
        hint = 'Chưa thấy vật thể trong khung • Đưa rác vào giữa';
      } else {
        hint = 'OK • Ảnh đạt chuẩn • Có thể chụp';
      }

      if (hint != _qualityHint) {
        setState(() => _qualityHint = hint);
      }
    });
  }

  @override
  void dispose() {
    _uiTimer?.cancel();
    try {
      _controller?.stopImageStream();
    } catch (_) {}
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _goNextAfterProcessed({
    required Uint8List bytes,
    required String imagePath,
    required String source,
    double? qualityScore,
    img.Image? decodedImage,
  }) async {
    // Run model then show result
    try {
      final pred = decodedImage == null
          ? await GarbageClassifier.instance.predictFromImageBytes(bytes)
          : await GarbageClassifier.instance.predictFromDecodedImage(
              decodedImage,
            );
      final top2 = GarbageClassifier.instance.topK(pred.probs, k: 2);

      // Best-effort mission event tracking.
      unawaited(
        RewardsFirestoreService.instance.onWasteScanned().catchError((_) {}),
      );

      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => WasteResultScreen(
            predictedKey: GarbageClassifier.guideKeys[pred.index],
            predictedLabel: pred.label,
            confidence: pred.confidence,
            top2: top2,
            imagePath: imagePath,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Lỗi chạy model: $e')));
    }
  }

  /// Chụp 1 ảnh duy nhất -> crop theo khung hiển thị trên UI -> detect luôn và chuyển sang màn kết quả.
  Future<void> _captureOneCropAndPreview({
    required Rect overlayRectOnScreen,
  }) async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (_busy) return;

    // Always allow capture (independent of classifier accuracy)
    final okLight = _rtLuma >= _minLuma;
    final okTexture = _rtStd >= _minStd;
    final okStable = _rtMotion <= _maxMotion;
    final okEdge = _rtEdge >= _minEdge;
    final qualityOk = okLight && okTexture && okStable && okEdge;

    if (!qualityOk) {
      // Warn but still proceed
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cảnh báo: $_qualityHint (vẫn sẽ chụp và chọn ảnh tốt nhất)',
          ),
        ),
      );
    }

    setState(() => _busy = true);

    // Stop stream for stable captures
    _uiTimer?.cancel();
    try {
      await c.stopImageStream();
    } catch (_) {}

    try {
      // 1 shot
      final file = await c.takePicture();
      final originalBytes = await File(file.path).readAsBytes();

      // Decode + bake EXIF orientation (để crop không bị lệch do ảnh xoay)
      final decoded0 = img.decodeImage(originalBytes);
      if (decoded0 == null) {
        throw Exception('Không decode được ảnh chụp');
      }
      final decoded = img.bakeOrientation(decoded0);

      // Rect overlay trên màn hình (theo tỉ lệ kích thước màn hình, trừ 20%)
      final screenSize = MediaQuery.of(context).size;

      final previewSize = c.value.previewSize;
      if (previewSize == null) {
        throw Exception('Không lấy được previewSize từ camera');
      }

      final cropRect = _mapOverlayToImageRectCover(
        widgetSize: screenSize,
        previewSize: Size(previewSize.width, previewSize.height),
        imageSize: Size(decoded.width.toDouble(), decoded.height.toDouble()),
        overlayRect: overlayRectOnScreen,
      );

      final x = cropRect.left.round().clamp(0, decoded.width - 1);
      final y = cropRect.top.round().clamp(0, decoded.height - 1);
      final w = cropRect.width.round().clamp(1, decoded.width - x);
      final h = cropRect.height.round().clamp(1, decoded.height - y);

      final cropped = img.copyCrop(decoded, x: x, y: y, width: w, height: h);
      final croppedBytes = Uint8List.fromList(
        img.encodeJpg(cropped, quality: 82),
      );

      // Lưu tạm ra file
      final dir = await getTemporaryDirectory();
      final outPath =
          '${dir.path}/camera_crop_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final writeFuture = File(
        outPath,
      ).writeAsBytes(croppedBytes, flush: false);
      final predFuture = GarbageClassifier.instance.predictFromDecodedImage(
        cropped,
      );
      final outFile = await writeFuture;
      final pred = await predFuture;
      final top2 = GarbageClassifier.instance.topK(pred.probs, k: 2);
      unawaited(
        RewardsFirestoreService.instance.onWasteScanned().catchError((_) {}),
      );

      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => WasteResultScreen(
            predictedKey: GarbageClassifier.guideKeys[pred.index],
            predictedLabel: pred.label,
            confidence: pred.confidence,
            top2: top2,
            imagePath: outFile.path,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Lỗi chụp/xử lý ảnh: $e')));

      // Restart stream if still on this screen
      await Future.delayed(const Duration(milliseconds: 80));
      if (mounted) {
        try {
          _startQualityStream();
        } catch (_) {}
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Map overlay rect (screen coordinates) -> image rect, assuming preview is displayed with "cover".
  Rect _mapOverlayToImageRectCover({
    required Size widgetSize,
    required Size previewSize,
    required Size imageSize,
    required Rect overlayRect,
  }) {
    // previewSize often comes as landscape; normalize to widget orientation
    final bool widgetPortrait = widgetSize.height >= widgetSize.width;
    final bool previewPortrait = previewSize.height >= previewSize.width;
    Size p = previewSize;
    if (widgetPortrait != previewPortrait) {
      p = Size(previewSize.height, previewSize.width);
    }

    // BoxFit.cover scale (preview -> widget)
    final double scale = math.max(
      widgetSize.width / p.width,
      widgetSize.height / p.height,
    );
    final double displayedW = p.width * scale;
    final double displayedH = p.height * scale;
    final double dx = (widgetSize.width - displayedW) / 2.0;
    final double dy = (widgetSize.height - displayedH) / 2.0;

    // overlay (widget) -> preview coords
    final Rect overlayInPreview = Rect.fromLTWH(
      (overlayRect.left - dx) / scale,
      (overlayRect.top - dy) / scale,
      overlayRect.width / scale,
      overlayRect.height / scale,
    );

    // clamp to preview bounds
    final left = overlayInPreview.left.clamp(0.0, p.width.toDouble());
    final top = overlayInPreview.top.clamp(0.0, p.height.toDouble());
    final right = overlayInPreview.right.clamp(0.0, p.width.toDouble());
    final bottom = overlayInPreview.bottom.clamp(0.0, p.height.toDouble());

    final Rect clamped = Rect.fromLTRB(left, top, right, bottom);

    // preview coords -> image coords
    final double sx = imageSize.width / p.width;
    final double sy = imageSize.height / p.height;

    return Rect.fromLTWH(
      clamped.left * sx,
      clamped.top * sy,
      clamped.width * sx,
      clamped.height * sy,
    );
  }

  Future<String?> _cropImage(String path) async {
    final cropped = await ImageCropper().cropImage(
      sourcePath: path,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop ảnh',
          toolbarWidgetColor: Colors.white,
          hideBottomControls: false,
          lockAspectRatio: false,

          // ✅ Đặt presets ở đây (KHÔNG đặt ở cropImage)
          initAspectRatio: CropAspectRatioPreset.original,
          aspectRatioPresets: const [
            CropAspectRatioPreset.original,
            CropAspectRatioPreset.square,
            CropAspectRatioPreset.ratio3x2,
            CropAspectRatioPreset.ratio4x3,
            CropAspectRatioPreset.ratio16x9,
          ],
        ),
        IOSUiSettings(title: 'Crop ảnh', aspectRatioLockEnabled: false),
      ],
    );

    return cropped?.path;
  }

  Future<CroppedFile?> _cropPickedImage(String sourcePath) async {
    try {
      final cropped = await ImageCropper().cropImage(
        sourcePath: sourcePath,
        compressFormat: ImageCompressFormat.jpg,
        compressQuality: 85,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop ảnh',
            toolbarColor: Colors.black,
            toolbarWidgetColor: Colors.white,
            hideBottomControls: false,
            // lockAspectRatio: false,
            //
            // initAspectRatio: CropAspectRatioPreset.original,
            // aspectRatioPresets: const [
            //   CropAspectRatioPreset.original,
            //   CropAspectRatioPreset.square,
            //   CropAspectRatioPreset.ratio4x3,
            //   CropAspectRatioPreset.ratio16x9,
            // ],
            lockAspectRatio: true,
            initAspectRatio: CropAspectRatioPreset.square,
            aspectRatioPresets: const [CropAspectRatioPreset.square],
          ),
          IOSUiSettings(title: 'Crop ảnh', aspectRatioLockEnabled: false),
        ],
      );

      return cropped; // CroppedFile?
    } catch (_) {
      return null;
    }
  }

  Future<void> _pickFromGallery() async {
    if (_busy) return;

    final picker = ImagePicker();
    final xfile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (xfile == null) return;

    setState(() => _busy = true);
    try {
      final originalBytes = await xfile.readAsBytes();

      // Mở màn hình crop thuần Flutter
      final Uint8List? croppedBytes = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CropWasteImageScreen(imageBytes: originalBytes),
        ),
      );

      if (croppedBytes == null) return;

      // Lưu tạm ra file để bạn dùng imagePath như cũ
      final dir = await getTemporaryDirectory();
      final outPath =
          '${dir.path}/cropped_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final writeFuture = File(
        outPath,
      ).writeAsBytes(croppedBytes, flush: false);
      final decoded = img.decodeImage(croppedBytes);
      final outFile = await writeFuture;

      if (!mounted) return;
      await _goNextAfterProcessed(
        bytes: croppedBytes,
        imagePath: outFile.path,
        source: 'gallery',
        qualityScore: null,
        decodedImage: decoded == null ? null : img.bakeOrientation(decoded),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Lỗi chọn/crop ảnh: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _buildFullScreenCameraPreview() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) {
      return const ColoredBox(color: Colors.black);
    }

    final size = MediaQuery.of(context).size;
    final deviceRatio = size.width / size.height;

    final isPortrait =
        MediaQuery.of(context).orientation == Orientation.portrait;
    final cameraRatio = c.value.aspectRatio;
    final previewRatio = isPortrait ? (1 / cameraRatio) : cameraRatio;

    final scale = previewRatio / deviceRatio;

    return Center(
      child: Transform.scale(
        scale: scale,
        child: AspectRatio(aspectRatio: previewRatio, child: CameraPreview(c)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF2D1676);
    final size = MediaQuery.of(context).size;
    final overlayWidth = size.width * 0.90;
    final overlayHeight =
        size.height * 0.60; // chiều cao khung crop lấy 60% màn hình

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Positioned.fill(child: _buildFullScreenCameraPreview()),

          // guide frame
          Center(
            child: SizedBox(
              width: overlayWidth,
              height: overlayHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.18),
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: CustomPaint(painter: _CornerPainter(color: green)),
                  ),
                ],
              ),
            ),
          ),

          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _RoundIconButton(
                    icon: Icons.close,
                    onTap: () => Navigator.pop(context),
                  ),
                  _RoundIconButton(
                    icon: _flashOn ? Icons.flash_on : Icons.flash_off,
                    onTap: () async {
                      final c = _controller;
                      if (c == null) return;
                      final next = _flashOn ? FlashMode.off : FlashMode.torch;
                      try {
                        await c.setFlashMode(next);
                        setState(() => _flashOn = !_flashOn);
                      } catch (_) {}
                    },
                  ),
                ],
              ),
            ),
          ),

          SafeArea(
            top: false,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.55),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.12),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.max, // đổi min -> max
                        children: [
                          Icon(
                            Icons.center_focus_strong,
                            color: green,
                            size: 20,
                          ),
                          const SizedBox(width: 10),

                          Expanded(
                            // ⭐ ép Text co lại theo chiều ngang
                            child: Text(
                              _qualityHint,
                              maxLines: 2,
                              softWrap: true,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _RoundIconButton(
                          icon: Icons.photo_library_outlined,
                          onTap: _pickFromGallery,
                        ),
                        GestureDetector(
                          onTap: _busy
                              ? null
                              : () => _captureOneCropAndPreview(
                                  overlayRectOnScreen: Rect.fromLTWH(
                                    (size.width - overlayWidth) / 2,
                                    (size.height - overlayHeight) / 2,
                                    overlayWidth,
                                    overlayHeight,
                                  ),
                                ),
                          child: Container(
                            width: 84,
                            height: 84,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: green.withOpacity(_busy ? 0.35 : 1.0),
                                width: 5,
                              ),
                              color: _busy
                                  ? Colors.grey.shade300
                                  : Colors.white,
                            ),
                            child: _busy
                                ? const Center(
                                    child: CircularProgressIndicator(),
                                  )
                                : null,
                          ),
                        ),
                        _RoundIconButton(
                          icon: Icons.restart_alt,
                          onTap: () async {
                            await _initCamera();
                          },
                        ),
                      ],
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

class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoundIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(40),
      onTap: onTap,
      child: Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.32),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 28),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  final Color color;
  _CornerPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const len = 34.0;
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);

    // top-left
    canvas.drawLine(
      Offset(rect.left + 18, rect.top + 18),
      Offset(rect.left + 18 + len, rect.top + 18),
      paint,
    );
    canvas.drawLine(
      Offset(rect.left + 18, rect.top + 18),
      Offset(rect.left + 18, rect.top + 18 + len),
      paint,
    );
    // top-right
    canvas.drawLine(
      Offset(rect.right - 18, rect.top + 18),
      Offset(rect.right - 18 - len, rect.top + 18),
      paint,
    );
    canvas.drawLine(
      Offset(rect.right - 18, rect.top + 18),
      Offset(rect.right - 18, rect.top + 18 + len),
      paint,
    );
    // bottom-left
    canvas.drawLine(
      Offset(rect.left + 18, rect.bottom - 18),
      Offset(rect.left + 18 + len, rect.bottom - 18),
      paint,
    );
    canvas.drawLine(
      Offset(rect.left + 18, rect.bottom - 18),
      Offset(rect.left + 18, rect.bottom - 18 - len),
      paint,
    );
    // bottom-right
    canvas.drawLine(
      Offset(rect.right - 18, rect.bottom - 18),
      Offset(rect.right - 18 - len, rect.bottom - 18),
      paint,
    );
    canvas.drawLine(
      Offset(rect.right - 18, rect.bottom - 18),
      Offset(rect.right - 18, rect.bottom - 18 - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
