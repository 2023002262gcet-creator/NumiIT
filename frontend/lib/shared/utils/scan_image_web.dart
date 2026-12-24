import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/providers/settings_provider.dart';

final Map<String, Uint8List> _webImageCache = {};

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

  if (path.contains('/scans/files/')) {
    return _AuthenticatedWebImage(
      url: path,
      width: width,
      height: height,
      fit: fit,
      onError: onError,
    );
  }

  return Image.network(
    path,
    width: width,
    height: height,
    fit: fit,
    errorBuilder: errorBuilder,
  );
}

class _AuthenticatedWebImage extends StatefulWidget {
  const _AuthenticatedWebImage({
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.onError,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final VoidCallback? onError;

  @override
  State<_AuthenticatedWebImage> createState() => _AuthenticatedWebImageState();
}

class _AuthenticatedWebImageState extends State<_AuthenticatedWebImage> {
  Uint8List? _bytes;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _AuthenticatedWebImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _bytes = null;
      _failed = false;
      _load();
    }
  }

  Future<void> _load() async {
    final cached = _webImageCache[widget.url];
    if (cached != null) {
      setState(() => _bytes = cached);
      return;
    }

    try {
      String? token;
      try {
        token = sharedPrefs.getString('numiit_secure_token') ??
            sharedPrefs.getString('auth_token');
      } catch (_) {}

      final response = await Dio().get<List<int>>(
        widget.url,
        options: Options(
          responseType: ResponseType.bytes,
          headers: (token != null && token.isNotEmpty)
              ? {'Authorization': 'Bearer $token'}
              : null,
        ),
      );
      final data = response.data;
      if (data == null || data.isEmpty) {
        throw StateError('Empty image bytes');
      }
      final bytes = Uint8List.fromList(data);
      if (_webImageCache.length > 60) {
        _webImageCache.remove(_webImageCache.keys.first);
      }
      _webImageCache[widget.url] = bytes;
      if (mounted) {
        setState(() => _bytes = bytes);
      }
    } catch (_) {
      if (widget.onError != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => widget.onError!());
      }
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return _placeholder(widget.width, widget.height);
    }
    if (_bytes == null) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: const Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    return Image.memory(
      _bytes!,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
    );
  }
}

Widget _placeholder(double? width, double? height) {
  return Container(
    width: width,
    height: height,
    color: Colors.grey.shade300,
    child: const Icon(Icons.monetization_on),
  );
}
