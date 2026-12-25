import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../core/providers/settings_provider.dart';

Widget buildScanImage(
  String path, {
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
  VoidCallback? onError,
}) {
  Widget errorBuilder(BuildContext context, Object error, StackTrace? stackTrace) {
    if (kDebugMode) {
      debugPrint('ScanImage load failed for "$path": $error');
    }
    if (onError != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onError());
    }
    return _placeholder(context, width, height);
  }

  if (path.isEmpty) {
    return _placeholder(null, width, height);
  }

  if (path.startsWith('http://') || path.startsWith('https://')) {
    Map<String, String>? headers;
    if (path.contains('/scans/files/')) {
      try {
        final token = sharedPrefs.getString('numiit_secure_token') ??
            sharedPrefs.getString('auth_token');
        if (token != null && token.isNotEmpty) {
          headers = {'Authorization': 'Bearer $token'};
        }
      } catch (_) {}
    }
    return Image.network(
      path,
      headers: headers,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: errorBuilder,
    );
  }

  String filePath = path;
  if (filePath.startsWith('file://')) {
    try {
      filePath = Uri.parse(filePath).toFilePath();
    } catch (_) {}
  }

  return Image.file(
    File(filePath),
    width: width,
    height: height,
    fit: fit,
    errorBuilder: errorBuilder,
  );
}

Widget _placeholder(BuildContext? context, double? width, double? height) {
  final isDark = context != null && Theme.of(context).brightness == Brightness.dark;
  return Container(
    width: width,
    height: height,
    color: isDark ? Colors.white10 : Colors.grey.shade200,
    child: Icon(
      Icons.image_outlined,
      color: isDark ? Colors.white38 : Colors.grey.shade500,
      size: 28,
    ),
  );
}
