import 'package:flutter/material.dart';
import '../../core/models/scan_result.dart';
import '../../shared/utils/scan_image.dart';
import '../../shared/widgets/bounding_box_painter.dart';

void openFullscreenImage(BuildContext context, ScanResult scan, int selectedIndex) {
  showDialog<void>(
    context: context,
    builder: (ctx) => _FullscreenImageDialog(scan: scan, selectedIndex: selectedIndex),
  );
}

class _FullscreenImageDialog extends StatefulWidget {
  const _FullscreenImageDialog({required this.scan, required this.selectedIndex});

  final ScanResult scan;
  final int selectedIndex;

  @override
  State<_FullscreenImageDialog> createState() => _FullscreenImageDialogState();
}

class _FullscreenImageDialogState extends State<_FullscreenImageDialog> {
  Size? _imageSize;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: EdgeInsets.zero,
      child: Stack(
        children: [
          InteractiveViewer(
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
          Positioned(
            top: 16,
            right: 16,
            child: IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 30),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }
}
