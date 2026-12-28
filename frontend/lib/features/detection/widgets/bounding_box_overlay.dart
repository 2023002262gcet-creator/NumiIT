import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/models/detected_region.dart';
import '../../../shared/utils/scan_image.dart';

class BoundingBoxOverlay extends StatefulWidget {
  const BoundingBoxOverlay({
    super.key,
    required this.imagePath,
    required this.regions,
    this.height = 300,
    this.onImageError,
  });

  final String imagePath;
  final List<DetectedRegion> regions;
  final double height;
  final VoidCallback? onImageError;

  @override
  State<BoundingBoxOverlay> createState() => _BoundingBoxOverlayState();
}

class _BoundingBoxOverlayState extends State<BoundingBoxOverlay> {
  Size? _imageSize;

  @override
  void didUpdateWidget(covariant BoundingBoxOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath) {
      _imageSize = null;
    }
  }

  Rect _fittedImageRect(Size containerSize) {
    final imgSize = _imageSize;
    if (imgSize == null || imgSize.width <= 0 || imgSize.height <= 0) {
      return Offset.zero & containerSize;
    }
    final fitted = applyBoxFit(BoxFit.contain, imgSize, containerSize);
    return Alignment.center.inscribe(fitted.destination, Offset.zero & containerSize);
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final containerSize = Size(constraints.maxWidth, constraints.maxHeight);
            final imageRect = _fittedImageRect(containerSize);
            return Stack(
              fit: StackFit.expand,
              children: [
                ScanImage(
                  key: ValueKey(widget.imagePath),
                  path: widget.imagePath,
                  fit: BoxFit.contain,
                  width: containerSize.width,
                  height: containerSize.height,
                  onImageError: widget.onImageError,
                  onImageSize: (size) {
                    if (mounted && _imageSize != size) {
                      setState(() => _imageSize = size);
                    }
                  },
                ),
                ...widget.regions.asMap().entries.map((entry) {
                  final i = entry.key;
                  final r = entry.value;
                  final leftNorm = r.boundingBox.left.clamp(0.0, 1.0);
                  final topNorm = r.boundingBox.top.clamp(0.0, 1.0);
                  final widthNorm = r.boundingBox.width.clamp(0.0, 1.0 - leftNorm);
                  final heightNorm = r.boundingBox.height.clamp(0.0, 1.0 - topNorm);
                  if (widthNorm <= 0 || heightNorm <= 0) {
                    return const Positioned(
                      left: 0,
                      top: 0,
                      width: 0,
                      height: 0,
                      child: SizedBox.shrink(),
                    );
                  }
                  final boxLeft = imageRect.left + leftNorm * imageRect.width;
                  final boxTop = imageRect.top + topNorm * imageRect.height;
                  final boxWidth = widthNorm * imageRect.width;
                  final boxHeight = heightNorm * imageRect.height;
                  final labelInside = boxTop < 22;

                  return Positioned(
                    left: boxLeft,
                    top: boxTop,
                    width: boxWidth,
                    height: boxHeight,
                    child: _BBoxContent(
                      region: r,
                      labelInside: labelInside,
                    )
                        .animate()
                        .fadeIn(duration: 200.ms, delay: (300 * i).ms)
                        .scale(
                          begin: const Offset(0.9, 0.9),
                          end: const Offset(1, 1),
                          duration: 200.ms,
                          delay: (300 * i).ms,
                        ),
                  );
                }),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BBoxContent extends StatelessWidget {
  const _BBoxContent({
    required this.region,
    required this.labelInside,
  });

  final DetectedRegion region;
  final bool labelInside;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.accent, width: 2),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        Positioned(
          left: 0,
          top: labelInside ? 2 : -22,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'Region ${region.regionIndex + 1} — ${region.scriptName}',
              style: AppTypography.body(
                10,
                color: AppColors.primaryDark,
                weight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
