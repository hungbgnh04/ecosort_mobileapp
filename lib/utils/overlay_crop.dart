import 'dart:math';
import 'dart:ui';

/// Map overlay rect (in screen/widget coordinates) to rect in captured image coordinates.
/// Assumes the preview is displayed with BoxFit.cover (common for CameraPreview full-screen).
Rect mapOverlayToImageRect({
  required Size widgetSize, // size of CameraPreview widget on screen
  required Size
  previewSize, // camera preview stream size (from controller.value.previewSize)
  required Size imageSize, // captured JPEG decoded size (w,h)
  required Rect overlayRect, // overlay rect in widget coordinates
}) {
  // Step 1: previewSize is usually landscape; normalize orientation so it matches widget orientation
  // If widget is portrait but preview is landscape, swap.
  final bool widgetPortrait = widgetSize.height >= widgetSize.width;
  final bool previewPortrait = previewSize.height >= previewSize.width;

  Size p = previewSize;
  if (widgetPortrait != previewPortrait) {
    p = Size(previewSize.height, previewSize.width);
  }

  // Step 2: BoxFit.cover scaling (preview -> widget)
  final double scale = max(
    widgetSize.width / p.width,
    widgetSize.height / p.height,
  );

  final double displayedW = p.width * scale;
  final double displayedH = p.height * scale;

  // Offset of displayed preview inside widget (negative means cropped)
  final double dx = (widgetSize.width - displayedW) / 2.0;
  final double dy = (widgetSize.height - displayedH) / 2.0;

  // Step 3: Convert overlay rect from widget space -> preview space
  final Rect overlayInPreview = Rect.fromLTWH(
    (overlayRect.left - dx) / scale,
    (overlayRect.top - dy) / scale,
    overlayRect.width / scale,
    overlayRect.height / scale,
  );

  // Clamp to preview bounds
  final Rect clamped = Rect.fromLTWH(
    overlayInPreview.left.clamp(0.0, p.width.toDouble()),
    overlayInPreview.top.clamp(0.0, p.height.toDouble()),
    min(
      overlayInPreview.width,
      p.width.toDouble() - overlayInPreview.left.clamp(0.0, p.width.toDouble()),
    ),
    min(
      overlayInPreview.height,
      p.height.toDouble() -
          overlayInPreview.top.clamp(0.0, p.height.toDouble()),
    ),
  );

  // Step 4: Map preview coords -> image coords
  // Assume image has same orientation as preview portrait-normalized.
  final double sx = imageSize.width / p.width;
  final double sy = imageSize.height / p.height;

  return Rect.fromLTWH(
    clamped.left * sx,
    clamped.top * sy,
    clamped.width * sx,
    clamped.height * sy,
  );
}
