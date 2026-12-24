import 'dart:io';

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
    if (onError != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onError());
    }
    return _placeholder(width, height);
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
  return Image.file(
    File(path),
    width: width,
    height: height,
    fit: fit,
    errorBuilder: errorBuilder,
  );
}

Widget _placeholder(double? width, double? height) {
  return Container(
    width: width,
    height: height,
    color: Colors.grey.shade300,
    child: const Icon(Icons.monetization_on),
  );
}
