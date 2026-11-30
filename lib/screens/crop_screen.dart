import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

/// Crop screen UI theo mẫu thiết kế (deep purple + toolbar Xoay / Tỉ lệ / Lật + nút Hủy/Xác nhận).
///
/// - Không dùng image_cropper => tránh crash "Reply already submitted" trên một số ROM.
/// - Trả về Uint8List (bytes) của ảnh đã crop qua Navigator.pop(context, bytes).
class CropWasteImageScreen extends StatefulWidget {
  final Uint8List imageBytes;

  /// Nếu true: mặc định khóa tỉ lệ 1:1.
  final bool defaultSquare;

  const CropWasteImageScreen({
    super.key,
    required this.imageBytes,
    this.defaultSquare = false,
  });

  @override
  State<CropWasteImageScreen> createState() => _CropWasteImageScreenState();
}

class _CropWasteImageScreenState extends State<CropWasteImageScreen> {
  static const _primary = Color(0xFF2D1676);
  static const _bgDark = Color(0xFF150D2D);
  static const _neutralDark = Color(0xFF211445);
  static const _neutralMuted = Color(0xFF3A2A63);

  final CropController _controller = CropController();

  bool _cropping = false;
  double? _aspectRatio; // null = free

  // Flip được làm bằng cách biến đổi bytes rồi rebuild Crop widget.
  int _imageVersion = 0;
  late Uint8List _workingBytes;

  @override
  void initState() {
    super.initState();
    _workingBytes = widget.imageBytes;
    if (widget.defaultSquare) {
      _aspectRatio = 1.0;
    }
  }

  Future<void> _flipHorizontal() async {
    // Decode + flip + encode (tốn CPU nhẹ nhưng chỉ chạy khi user bấm).
    try {
      final decoded = img.decodeImage(_workingBytes);
      if (decoded == null) return;
      final flipped = img.flipHorizontal(decoded);
      final out = img.encodeJpg(flipped, quality: 95);
      setState(() {
        _workingBytes = Uint8List.fromList(out);
        _imageVersion++;
      });
    } catch (_) {
      // ignore
    }
  }

  void _rotate90() {
    // crop_your_image có rotateRight/rotateLeft tuỳ version.
    // Dùng dynamic để không vỡ compile nếu API khác nhau.
    try {
      final dyn = _controller as dynamic;
      dyn.rotateRight();
      return;
    } catch (_) {}
    try {
      final dyn = _controller as dynamic;
      dyn.rotateLeft();
      return;
    } catch (_) {}
  }

  Future<void> _pickAspectRatio() async {
    final picked = await showModalBottomSheet<_RatioOption>(
      context: context,
      backgroundColor: _neutralDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Chọn tỉ lệ',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),
                _ratioTile(_RatioOption.free),
                _ratioTile(_RatioOption.square),
                _ratioTile(_RatioOption.r4_3),
                _ratioTile(_RatioOption.r16_9),
                const SizedBox(height: 6),
              ],
            ),
          ),
        );
      },
    );

    if (picked == null) return;
    setState(() {
      _aspectRatio = switch (picked) {
        _RatioOption.free => null,
        _RatioOption.square => 1.0,
        _RatioOption.r4_3 => 4 / 3,
        _RatioOption.r16_9 => 16 / 9,
      };
    });
  }

  Widget _ratioTile(_RatioOption opt) {
    String title;
    String subtitle;
    switch (opt) {
      case _RatioOption.free:
        title = 'Tự do';
        subtitle = 'Giữ nguyên / kéo thả tự do';
        break;
      case _RatioOption.square:
        title = 'Vuông (1:1)';
        subtitle = 'Phù hợp model train ảnh vuông';
        break;
      case _RatioOption.r4_3:
        title = '4:3';
        subtitle = 'Tỉ lệ phổ biến camera';
        break;
      case _RatioOption.r16_9:
        title = '16:9';
        subtitle = 'Màn hình rộng';
        break;
    }

    return ListTile(
      onTap: () => Navigator.pop(context, opt),
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: Colors.white70, fontSize: 12),
      ),
      trailing: const Icon(Icons.chevron_right, color: Colors.white54),
    );
  }

  void _confirmCrop() {
    if (_cropping) return;
    setState(() => _cropping = true);
    _controller.crop();
  }

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: _bgDark,
      body: Column(
        children: [
          SizedBox(height: safeTop),

          // Top bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => Navigator.pop(context),
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.close, color: Colors.white),
                  ),
                ),
                const Expanded(
                  child: Center(
                    child: Text(
                      'Cắt ảnh rác thải',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 40), // spacer
              ],
            ),
          ),

          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Kéo các góc để chọn vùng chứa rác thải',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white60, fontSize: 13),
            ),
          ),

          const SizedBox(height: 12),

          // Crop area
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: AspectRatio(
                  aspectRatio: 3 / 4,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      color: _neutralDark,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Crop(
                              key: ValueKey(_imageVersion),
                              image: _workingBytes,
                              controller: _controller,
                              aspectRatio: _aspectRatio,
                              withCircleUi: false,
                              baseColor: _neutralDark,
                              maskColor: _bgDark.withOpacity(0.70),
                              onCropped: (bytes) {
                                if (!mounted) return;
                                Navigator.pop(context, bytes);
                              },
                              // Làm mượt UI
                              cornerDotBuilder: (size, edgeAlignment) {
                                return _CornerDot(size: size);
                              },
                            ),
                          ),

                          // Optional grid overlay (rule of thirds) - luôn vẽ nhẹ.
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _ThirdsGridPainter(
                                  color: Colors.white.withOpacity(0.25),
                                ),
                              ),
                            ),
                          ),

                          if (_cropping)
                            Positioned.fill(
                              child: Container(
                                color: Colors.black26,
                                child: const Center(
                                  child: CircularProgressIndicator(),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Toolbox row
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _ToolButton(
                  icon: Icons.crop_rotate,
                  label: 'Xoay',
                  onTap: _rotate90,
                ),
                _ToolButton(
                  icon: Icons.aspect_ratio,
                  label: 'Tỉ lệ',
                  onTap: _pickAspectRatio,
                ),
                _ToolButton(
                  icon: Icons.flip,
                  label: 'Lật',
                  onTap: _flipHorizontal,
                ),
              ],
            ),
          ),

          // Bottom action bar
          Container(
            decoration: BoxDecoration(
              color: _neutralDark.withOpacity(0.85),
              border: Border(
                top: BorderSide(color: Colors.white.withOpacity(0.06)),
              ),
            ),
            padding: EdgeInsets.fromLTRB(
              16,
              14,
              16,
              16 + math.max(0, MediaQuery.paddingOf(context).bottom),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: _cropping
                            ? null
                            : () => Navigator.pop(context),
                        child: const Text(
                          'Hủy',
                          style: TextStyle(
                            color: Colors.white60,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _cropping ? null : _confirmCrop,
                        icon: const Icon(Icons.check_circle, size: 20),
                        label: const Text(
                          'Xác nhận',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: 120,
                  height: 6,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(999),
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

enum _RatioOption { free, square, r4_3, r16_9 }

class _ToolButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const muted = Color(0xFF3A2A63);
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: muted.withOpacity(0.45),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white70),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CornerDot extends StatelessWidget {
  final double size;
  const _CornerDot({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFF2D1676), width: 3),
        borderRadius: BorderRadius.circular(6),
        color: Colors.transparent,
      ),
    );
  }
}

class _ThirdsGridPainter extends CustomPainter {
  final Color color;
  const _ThirdsGridPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;

    // 3x3 grid
    final x1 = size.width / 3;
    final x2 = size.width * 2 / 3;
    final y1 = size.height / 3;
    final y2 = size.height * 2 / 3;

    canvas.drawLine(Offset(x1, 0), Offset(x1, size.height), p);
    canvas.drawLine(Offset(x2, 0), Offset(x2, size.height), p);
    canvas.drawLine(Offset(0, y1), Offset(size.width, y1), p);
    canvas.drawLine(Offset(0, y2), Offset(size.width, y2), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
