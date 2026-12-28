import 'package:flutter/material.dart';
import 'scan_image_platform.dart';

export 'scan_image_platform.dart' show clearScanImageCache;

/// Displays a scan image from local path (mobile) or blob/network path (web).
class ScanImage extends StatelessWidget {
  const ScanImage({
    super.key,
    required this.path,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.onImageError,
    this.onImageSize,
  });

  final String path;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final VoidCallback? onImageError;
  final ValueChanged<Size>? onImageSize;

  @override
  Widget build(BuildContext context) {
    Widget child = buildScanImage(
      path,
      width: width,
      height: height,
      fit: fit,
      onError: onImageError,
      onImageSize: onImageSize,
    );

    if (borderRadius != null) {
      child = ClipRRect(borderRadius: borderRadius!, child: child);
    }
    return child;
  }
}
