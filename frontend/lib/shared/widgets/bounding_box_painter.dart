import 'package:flutter/material.dart';
import '../../core/models/detected_region.dart';

class BoundingBoxPainter extends CustomPainter {
  BoundingBoxPainter({
    required this.regions,
    this.selectedIndex,
  });

  final List<DetectedRegion> regions;
  final int? selectedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width == 0 || size.height == 0) return;

    for (int i = 0; i < regions.length; i++) {
      final region = regions[i];

      // Skip drawing if the region is unidentifiable (dash)
      final trans = region.transliteration.trim();
      if (trans == '—' || trans == '-') {
        continue;
      }

      final isSelected = selectedIndex == null || selectedIndex == i;
      final isPrimary = selectedIndex == null; // If null, highlight all, or maybe distinct colors

      final rect = Rect.fromLTWH(
        region.boundingBox.left * size.width,
        region.boundingBox.top * size.height,
        region.boundingBox.width * size.width,
        region.boundingBox.height * size.height,
      );

      // We'll use a dynamic color based on index to look like the YOLO output
      final color = isSelected
          ? Colors.primaries[i % Colors.primaries.length]
          : Colors.white.withOpacity(0.3);

      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 2.5 : 1.0;

      canvas.drawRect(rect, paint);

      if (isSelected) {
        // Draw label background
        final text = '${region.transliteration} ${(region.confidence * 100).toStringAsFixed(0)}%';
        final textSpan = TextSpan(
          text: text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        );
        final textPainter = TextPainter(
          text: textSpan,
          textDirection: TextDirection.ltr,
        );
        textPainter.layout(maxWidth: size.width);

        // Draw background box for text
        final textBgRect = Rect.fromLTWH(
          rect.left,
          rect.top > 16 ? rect.top - 16 : rect.top, // Prevent drawing off top
          textPainter.width + 4,
          16,
        );

        final bgPaint = Paint()
          ..color = color.withOpacity(0.8)
          ..style = PaintingStyle.fill;
        canvas.drawRect(textBgRect, bgPaint);

        textPainter.paint(canvas, Offset(textBgRect.left + 2, textBgRect.top + 1));
      }
    }
  }

  @override
  bool shouldRepaint(BoundingBoxPainter oldDelegate) {
    return oldDelegate.regions != regions || oldDelegate.selectedIndex != selectedIndex;
  }
}
