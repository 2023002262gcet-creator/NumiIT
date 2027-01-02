
import 'package:flutter/material.dart';
import '../../core/models/scan_result.dart';
import '../../shared/utils/scan_image.dart';
import '../../shared/widgets/bounding_box_painter.dart';

void openFullscreenImage(BuildContext context, ScanResult scan, int selectedIndex) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => _FullscreenImageView(scan: scan, selectedIndex: selectedIndex),
    ),
  );
}

class _FullscreenImageView extends StatefulWidget {
  const _FullscreenImageView({required this.scan, required this.selectedIndex});

  final ScanResult scan;
  final int selectedIndex;

  @override
  State<_FullscreenImageView> createState() => _FullscreenImageViewState();
}

class _FullscreenImageViewState extends State<_FullscreenImageView> {
  Size? _imageSize;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: InteractiveViewer(
        minScale: 1.0,
        maxScale: 5.0,
        child: Center(
          child: CustomPaint(
            foregroundPainter: BoundingBoxPainter(
              regions: widget.scan.regions,
              selectedIndex: widget.selectedIndex,
              imageSize: _imageSize,
            ),
            child: ScanImage(
              path: widget.scan.imageLocalPath,
              fit: BoxFit.contain,
              onImageSize: (size) {
                if (mounted && _imageSize != size) {
                  setState(() => _imageSize = size);
                }
              },
            ),
          ),
        ),
      ),
    );
  }
}
