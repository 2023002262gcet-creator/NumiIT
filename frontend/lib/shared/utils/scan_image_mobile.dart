import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/dio_client.dart';
import '../../core/services/secure_storage_service.dart';

void clearScanImageCache() {}

Widget buildScanImage(
  String path, {
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
  VoidCallback? onError,
  ValueChanged<Size>? onImageSize,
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

  Widget loadingBuilder(BuildContext context, Widget child, ImageChunkEvent? progress) {
    if (progress == null) return child;
    return SizedBox(
      width: width,
      height: height,
      child: Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            value: progress.expectedTotalBytes != null
                ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes!
                : null,
          ),
        ),
      ),
    );
  }

  if (path.isEmpty) {
    return _placeholder(null, width, height);
  }

  if (path.startsWith('http://') || path.startsWith('https://')) {
    Map<String, String>? headers;
    final needsAuth = isTrustedScanFileUrl(path);
    if (needsAuth) {
      try {
        final token = sharedPrefs.getString('numiit_secure_token') ??
            sharedPrefs.getString('auth_token');
        if (token != null && token.isNotEmpty) {
          headers = {'Authorization': 'Bearer $token'};
        }
      } catch (_) {}
    }

    if (needsAuth && headers == null) {
      return _AuthNetworkImage(
        url: path,
        width: width,
        height: height,
        fit: fit,
        onError: onError,
        onImageSize: onImageSize,
        errorBuilder: errorBuilder,
        loadingBuilder: loadingBuilder,
      );
    }

    final provider = NetworkImage(path, headers: headers);
    return _SizeReportingImage(
      provider: provider,
      width: width,
      height: height,
      fit: fit,
      onImageSize: onImageSize,
      errorBuilder: errorBuilder,
      loadingBuilder: loadingBuilder,
    );
  }

  String filePath = path;
  if (filePath.startsWith('file://')) {
    try {
      filePath = Uri.parse(filePath).toFilePath();
    } catch (_) {}
  }

  final provider = FileImage(File(filePath));
  return _SizeReportingImage(
    provider: provider,
    width: width,
    height: height,
    fit: fit,
    onImageSize: onImageSize,
    errorBuilder: errorBuilder,
  );
}

class _AuthNetworkImage extends StatefulWidget {
  const _AuthNetworkImage({
    required this.url,
    required this.width,
    required this.height,
    required this.fit,
    required this.onError,
    required this.onImageSize,
    required this.errorBuilder,
    required this.loadingBuilder,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final VoidCallback? onError;
  final ValueChanged<Size>? onImageSize;
  final ImageErrorWidgetBuilder errorBuilder;
  final ImageLoadingBuilder loadingBuilder;

  @override
  State<_AuthNetworkImage> createState() => _AuthNetworkImageState();
}

class _AuthNetworkImageState extends State<_AuthNetworkImage> {
  String? _token;
  bool _resolved = false;

  @override
  void initState() {
    super.initState();
    _loadToken();
  }

  @override
  void didUpdateWidget(covariant _AuthNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _resolved = false;
      _token = null;
      _loadToken();
    }
  }

  Future<void> _loadToken() async {
    String? token;
    try {
      token = await SecureStorageService().getAuthToken();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _token = token;
      _resolved = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_resolved) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: const Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    final headers = (_token != null && _token!.isNotEmpty)
        ? {'Authorization': 'Bearer $_token'}
        : null;
    final provider = NetworkImage(widget.url, headers: headers);
    return _SizeReportingImage(
      provider: provider,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      onImageSize: widget.onImageSize,
      errorBuilder: widget.errorBuilder,
      loadingBuilder: widget.loadingBuilder,
    );
  }
}

class _SizeReportingImage extends StatefulWidget {
  const _SizeReportingImage({
    required this.provider,
    required this.width,
    required this.height,
    required this.fit,
    required this.onImageSize,
    required this.errorBuilder,
    this.loadingBuilder,
  });

  final ImageProvider provider;
  final double? width;
  final double? height;
  final BoxFit fit;
  final ValueChanged<Size>? onImageSize;
  final ImageErrorWidgetBuilder errorBuilder;
  final ImageLoadingBuilder? loadingBuilder;

  @override
  State<_SizeReportingImage> createState() => _SizeReportingImageState();
}

class _SizeReportingImageState extends State<_SizeReportingImage> {
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void initState() {
    super.initState();
    _attachListener();
  }

  @override
  void didUpdateWidget(covariant _SizeReportingImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.provider != widget.provider ||
        oldWidget.onImageSize != widget.onImageSize) {
      _detachListener();
      _attachListener();
    }
  }

  void _attachListener() {
    if (widget.onImageSize == null) return;
    final stream = widget.provider.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (ImageInfo info, bool _) {
        final size = Size(
          info.image.width.toDouble(),
          info.image.height.toDouble(),
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onImageSize?.call(size);
        });
      },
      onError: (_, __) {},
    );
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  void _detachListener() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _detachListener();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Image(
      image: widget.provider,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      errorBuilder: widget.errorBuilder,
      loadingBuilder: widget.loadingBuilder,
    );
  }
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
