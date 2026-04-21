import 'dart:typed_data';

/// Đóng gói kết quả ảnh sau xử lý (crop/chọn ảnh tốt nhất/resize, ...)
/// để màn gọi có thể import thẳng vào pipeline preprocess + predict.
class ProcessedImageResult {
  /// Nếu ảnh đã được lưu ra file (thường là ảnh xử lý từ camera/gallery).
  final String? path;

  /// Bytes ảnh đã xử lý (ưu tiên dùng cho model input).
  final Uint8List bytes;

  /// Kích thước ảnh (pixel).
  final int width;
  final int height;

  /// Điểm chất lượng (nếu có, ví dụ chụp burst chọn ảnh tốt nhất).
  final double? qualityScore;

  const ProcessedImageResult({
    required this.bytes,
    this.path,
    required this.width,
    required this.height,
    this.qualityScore,
  });
}
