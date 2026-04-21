import 'dart:math';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;

/// Kết quả đánh giá nhanh chất lượng ảnh.
class QualityStatus {
  final bool ok;
  final String message; // gợi ý hiển thị cho người dùng
  final double brightness; // 0..1
  final double blurScore; // variance Laplacian (thấp = mờ)

  const QualityStatus({
    required this.ok,
    required this.message,
    required this.brightness,
    required this.blurScore,
  });
}

/// Tính độ sáng từ frame camera (Y plane) rất nhanh.
/// Trả về 0..1 (càng cao càng sáng).
double brightnessFromCameraImage(CameraImage image) {
  // Với YUV420, plane[0] là Y (luminance) 0..255.
  final plane = image.planes.first;
  final bytes = plane.bytes;
  if (bytes.isEmpty) return 0;

  // Sample thưa để nhẹ (lấy ~1/64 số pixel)
  final step = max(1, (bytes.length ~/ 4096));
  int sum = 0;
  int count = 0;
  for (int i = 0; i < bytes.length; i += step) {
    sum += bytes[i];
    count++;
  }
  if (count == 0) return 0;
  return (sum / count) / 255.0;
}

/// Blur score từ ảnh bytes (JPG/PNG): variance Laplacian (xấp xỉ).
/// - score thấp => ảnh mờ
/// - score cao => ảnh nét
///
/// Lưu ý: đây là heuristic nhẹ để gate input; không phải chỉ số tuyệt đối.
double blurScoreFromImageBytes(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return 0;

  // resize nhỏ để tính nhanh
  final small = img.copyResize(decoded, width: 128);
  final gray = img.grayscale(small);

  // 3x3 Laplacian kernel
  const k = <double>[
    0,  1, 0,
    1, -4, 1,
    0,  1, 0,
  ];

  double sum = 0;
  double sumSq = 0;
  int n = 0;

  for (int y = 1; y < gray.height - 1; y++) {
    for (int x = 1; x < gray.width - 1; x++) {
      int idx = 0;
      double v = 0.0;

      for (int ky = -1; ky <= 1; ky++) {
        for (int kx = -1; kx <= 1; kx++) {
          final p = gray.getPixel(x + kx, y + ky);

          // grayscale => r==g==b, lấy kênh r
          final double intensity = p.r.toDouble();

          v += intensity * k[idx++];
        }
      }

      sum += v;
      sumSq += v * v;
      n++;
    }
  }

  if (n == 0) return 0.0;

  final mean = sum / n;
  final variance = (sumSq / n) - (mean * mean);
  return variance < 0 ? 0.0 : variance;
}

/// Gate chất lượng ảnh theo guideline:
/// - quá tối => yêu cầu bật flash/ra chỗ sáng
/// - quá mờ => yêu cầu chụp lại
QualityStatus gateQuality({
  required double brightness,
  required double blurScore,
  double minBrightness = 0.22,
  double minBlurScore = 60, // heuristic (tùy thiết bị)
}) {
  if (brightness < minBrightness) {
    return QualityStatus(
      ok: false,
      message: 'Ảnh hơi tối. Hãy bật flash hoặc di chuyển ra nơi đủ sáng.',
      brightness: brightness,
      blurScore: blurScore,
    );
  }
  if (blurScore < minBlurScore) {
    return QualityStatus(
      ok: false,
      message: 'Ảnh bị mờ. Hãy giữ máy chắc tay và chụp lại.',
      brightness: brightness,
      blurScore: blurScore,
    );
  }
  return QualityStatus(
    ok: true,
    message: 'Giữ vật thể trong khung và chụp.',
    brightness: brightness,
    blurScore: blurScore,
  );
}
