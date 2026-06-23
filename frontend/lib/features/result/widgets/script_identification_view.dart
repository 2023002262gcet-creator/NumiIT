import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/models/scan_result.dart';
import 'confidence_bar.dart';

class ScriptIdentificationView extends StatelessWidget {
  const ScriptIdentificationView({super.key, required this.scan});

  final ScanResult scan;

  @override
  Widget build(BuildContext context) {
    final regions = [...scan.regions]..sort((a, b) {
        final rowDifference = a.boundingBox.top.compareTo(b.boundingBox.top);
        if (rowDifference.abs() > 0) return rowDifference;
        return a.boundingBox.left.compareTo(b.boundingBox.left);
      });
    final signs = regions
        .where((region) => region.glyphCount > 0)
        .map((region) => region.transliteration.trim())
        .where((sign) => sign.isNotEmpty && sign != '—' && sign != '-')
        .toList();
    final sequence = signs.join(' ');
    final confidence = scan.primaryConfidence;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final confidenceColor = confidence >= 0.8
        ? AppColors.successGreen
        : confidence >= 0.6
            ? AppColors.warningOrange
            : Colors.red.shade600;
    final confidenceLabel = confidence >= 0.8
        ? 'High confidence'
        : confidence >= 0.6
            ? 'Moderate confidence'
            : 'Low confidence';

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.xl,
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.brahmiBlue.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.translate_rounded,
                color: AppColors.brahmiBlue,
                size: 26,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${scan.primaryScript} detected',
                    style: AppTypography.display(24, color: onSurface),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    signs.isEmpty
                        ? 'No readable character signs were found.'
                        : '${signs.length} character ${signs.length == 1 ? 'sign' : 'signs'} found in the image.',
                    style: AppTypography.body(
                      14,
                      color: onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.05)
                : AppColors.brahmiBlue.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: AppColors.brahmiBlue.withValues(alpha: 0.2),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Recognized sign sequence',
                      style: AppTypography.body(
                        13,
                        color: onSurface.withValues(alpha: 0.65),
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (sequence.isNotEmpty)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Copy recognized signs',
                      icon: const Icon(Icons.copy_rounded, size: 19),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: sequence));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Recognized signs copied')),
                        );
                      },
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (signs.isEmpty)
                Text(
                  'Try a closer, sharper image with the inscription centered.',
                  style: AppTypography.body(15, color: onSurface),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < signs.length; i++)
                      Container(
                        constraints: const BoxConstraints(minWidth: 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.primaryDark : Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: AppColors.brahmiBlue.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              signs[i],
                              style: AppTypography.body(
                                16,
                                color: onSurface,
                                weight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${i + 1}',
                              style: AppTypography.body(
                                10,
                                color: onSurface.withValues(alpha: 0.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              if (sequence.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  sequence,
                  style: AppTypography.body(
                    16,
                    color: onSurface,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isDark ? Colors.white10 : Colors.black12,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.verified_outlined,
                      color: confidenceColor, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      confidenceLabel,
                      style: AppTypography.body(
                        14,
                        color: onSurface,
                        weight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    '${(confidence * 100).round()}%',
                    style: AppTypography.body(
                      15,
                      color: confidenceColor,
                      weight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ConfidenceBar(confidence: confidence),
              const SizedBox(height: 10),
              Text(
                confidence >= 0.6
                    ? 'The image contains shapes the model recognizes as ${scan.primaryScript} signs.'
                    : 'The detected shapes are uncertain. A sharper close-up may improve the result.',
                style: AppTypography.body(
                  13,
                  color: onSurface.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.accent.withValues(alpha: 0.08)
                : AppColors.confMedBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline_rounded, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'This result identifies the script and character signs. It does not identify the coin ruler, dynasty, date, or full meaning of the inscription.',
                  style: AppTypography.body(13, color: onSurface),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
