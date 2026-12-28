import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/providers/history_provider.dart';
import '../../../core/utils/error_formatter.dart';
import '../../../shared/utils/scan_image.dart';
import '../../../shared/widgets/gold_button.dart';

class TwoSidedCaptureDialog extends ConsumerStatefulWidget {
  const TwoSidedCaptureDialog({super.key, this.initialObversePath});

  final String? initialObversePath;

  static Future<void> show(BuildContext context, {String? initialObversePath}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TwoSidedCaptureDialog(initialObversePath: initialObversePath),
    );
  }

  @override
  ConsumerState<TwoSidedCaptureDialog> createState() => _TwoSidedCaptureDialogState();
}

class _TwoSidedCaptureDialogState extends ConsumerState<TwoSidedCaptureDialog> {
  String? _obversePath;
  String? _reversePath;
  bool _useGenealogy = true;

  @override
  void initState() {
    super.initState();
    _obversePath = widget.initialObversePath;
  }

  Future<void> _pickImage(bool isObverse, bool fromCamera) async {
    HapticFeedback.lightImpact();
    final imageService = ref.read(imageServiceProvider);
    String? path;

    try {
      if (fromCamera) {
        path = await imageService.pickFromCamera();
      } else {
        path = await imageService.pickFromGallery();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppErrorFormatter.snackBarMessage(e, isAdmin: false, action: 'load image'),
            ),
          ),
        );
      }
    }

    if (mounted && path != null) {
      setState(() {
        if (isObverse) {
          _obversePath = path;
        } else {
          _reversePath = path;
        }
      });
    }
  }

  void _startAnalysis() {
    if (_obversePath == null || _reversePath == null) return;
    HapticFeedback.mediumImpact();
    Navigator.pop(context);

    context.push(
      '/paired-detection',
      extra: {
        'obverse': _obversePath!,
        'reverse': _reversePath!,
        'useGenealogy': _useGenealogy,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.primaryMid : Colors.white;
    final canStart = _obversePath != null && _reversePath != null;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 28,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 28,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black12,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.flip, color: AppColors.accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Two-Sided Coin Scanner',
                      style: AppTypography.display(19, weight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Scan both sides of the coin to identify the ruler',
                      style: AppTypography.body(12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Side 1: Obverse Face Slot
          _buildFaceSlot(
            isObverse: true,
            title: '1. Front Face (Ruler Portrait)',
            subtitle: 'The side showing the king\'s head profile',
            path: _obversePath,
            borderColor: AppColors.accent,
            isDark: isDark,
          ),
          const SizedBox(height: 14),

          // Side 2: Reverse Legend Slot
          _buildFaceSlot(
            isObverse: false,
            title: '2. Back Side (Coin Inscription)',
            subtitle: 'The side showing ancient Brahmi letters & hill symbol',
            path: _reversePath,
            borderColor: Colors.tealAccent.shade400,
            isDark: isDark,
          ),
          const SizedBox(height: 14),

          // Lineage verification toggle switch
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? Colors.black12 : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.family_restroom, size: 20, color: AppColors.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Royal Lineage Verification',
                        style: AppTypography.body(12, weight: FontWeight.w700),
                      ),
                      Text(
                        'Auto-verifies father-son dynasty lineage',
                        style: AppTypography.body(10, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _useGenealogy,
                  activeThumbColor: AppColors.accent,
                  onChanged: (v) => setState(() => _useGenealogy = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Action Button
          GoldButton(
            label: canStart
                ? 'Identify Coin Ruler →'
                : 'Select Both Coin Sides to Continue',
            onTap: canStart ? _startAnalysis : null,
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: AppTypography.body(13, color: AppColors.textSecondary),
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildFaceSlot({
    required bool isObverse,
    required String title,
    required String subtitle,
    required String? path,
    required Color borderColor,
    required bool isDark,
  }) {
    final hasImage = path != null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.primaryMid : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasImage ? borderColor : (isDark ? Colors.white12 : Colors.black12),
          width: hasImage ? 2.0 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.body(13, weight: FontWeight.w700),
                    ),
                    Text(
                      subtitle,
                      style: AppTypography.body(10, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              if (hasImage)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.successGreen.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle, color: AppColors.successGreen, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        'Ready',
                        style: AppTypography.body(11, color: AppColors.successGreen, weight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (hasImage) ...[
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ScanImage(
                    path: path,
                    width: 70,
                    height: 70,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Face image loaded',
                        style: AppTypography.body(12, weight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.camera_alt, size: 14),
                            label: const Text('Camera', style: TextStyle(fontSize: 11)),
                            onPressed: () => _pickImage(isObverse, true),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.photo_library, size: 14),
                            label: const Text('Gallery', style: TextStyle(fontSize: 11)),
                            onPressed: () => _pickImage(isObverse, false),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? Colors.white12 : Colors.white,
                      foregroundColor: isDark ? Colors.white : Colors.black87,
                      elevation: 1,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.camera_alt, size: 18),
                    label: const Text('Capture Camera', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    onPressed: () => _pickImage(isObverse, true),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? Colors.white12 : Colors.white,
                      foregroundColor: isDark ? Colors.white : Colors.black87,
                      elevation: 1,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.photo_library, size: 18),
                    label: const Text('Pick Gallery', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    onPressed: () => _pickImage(isObverse, false),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
