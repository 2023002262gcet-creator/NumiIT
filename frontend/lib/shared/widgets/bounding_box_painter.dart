import 'package:flutter/material.dart';
import '../../core/models/detected_region.dart';

class BoundingBoxPainter extends CustomPainter {
  BoundingBoxPainter({
    required this.regions,
    this.selectedIndex,
    this.imageSize,
  });

  final List<DetectedRegion> regions;
  final int? selectedIndex;
  final Size? imageSize;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width == 0 || size.height == 0) return;

    Rect imageRect = Offset.zero & size;
    if (imageSize != null && imageSize!.width > 0 && imageSize!.height > 0) {
      final fitted = applyBoxFit(BoxFit.contain, imageSize!, size);
      imageRect = Alignment.center.inscribe(fitted.destination, Offset.zero & size);
    }

    for (int i = 0; i < regions.length; i++) {
      if (selectedIndex != null && selectedIndex != i) {
        continue;
      }

      final region = regions[i];

      // Skip drawing if the region is unidentifiable (dash)
      final trans = region.transliteration.trim();
      if (trans == '—' || trans == '-') {
        continue;
      }

      final left = region.boundingBox.left.clamp(0.0, 1.0);
      final top = region.boundingBox.top.clamp(0.0, 1.0);
      final width = region.boundingBox.width.clamp(0.0, 1.0 - left);
      final height = region.boundingBox.height.clamp(0.0, 1.0 - top);
      if (width <= 0 || height <= 0) continue;

      final rect = Rect.fromLTWH(
        imageRect.left + left * imageRect.width,
        imageRect.top + top * imageRect.height,
        width * imageRect.width,
        height * imageRect.height,
      );

      // Color the box red for clear visibility on the selected region
      const color = Colors.red;

      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;

      canvas.drawRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(BoundingBoxPainter oldDelegate) {
    return oldDelegate.regions != regions ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.imageSize != imageSize;
  }
}
