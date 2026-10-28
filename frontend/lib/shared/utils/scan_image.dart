import 'package:flutter/material.dart';
import '../../core/providers/settings_provider.dart';
import 'scan_image_platform.dart';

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
  });

  final String path;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final VoidCallback? onImageError;

  @override
  Widget build(BuildContext context) {
    String effectivePath = path;
    if (effectivePath.contains('/scans/files/') && !effectivePath.contains('token=')) {
      try {
        final token = sharedPrefs.getString('numiit_secure_token') ?? sharedPrefs.getString('auth_token');
        if (token != null && token.isNotEmpty) {
          final sep = effectivePath.contains('?') ? '&' : '?';
          effectivePath = '$effectivePath${sep}token=$token';
        }
      } catch (_) {}
    }

    Widget child = buildScanImage(effectivePath, width: width, height: height, fit: fit, onError: onImageError);

    if (borderRadius != null) {
      child = ClipRRect(borderRadius: borderRadius!, child: child);
    }
    return child;
  }
}
