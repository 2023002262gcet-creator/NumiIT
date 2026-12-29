import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/models/scan_result.dart';
import '../../../shared/utils/date_formatter.dart';
import '../../../shared/utils/scan_image.dart';
import '../../../shared/widgets/confidence_badge.dart';
import '../../../shared/widgets/script_tag.dart';

class HistoryCard extends StatelessWidget {
  const HistoryCard({
    super.key,
    required this.scan,
    this.onDelete,
    this.selected = false,
    this.onLongPress,
    this.onTap,
    this.coinNumber,
  });

  final ScanResult scan;
  final VoidCallback? onDelete;
  final bool selected;
  final VoidCallback? onLongPress;
  final VoidCallback? onTap;
  final int? coinNumber;

  @override
  Widget build(BuildContext context) {
    final region = scan.primaryRegion;
    final displayScript = (scan.primaryScript.trim().isNotEmpty &&
            scan.primaryScript.trim().toLowerCase() != 'unknown')
        ? scan.primaryScript
        : (region?.scriptName.isNotEmpty == true ? region!.scriptName : scan.primaryScript);
    return Dismissible(
      key: ValueKey(scan.id ?? scan.scannedAt.millisecondsSinceEpoch),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red.shade400,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        onDelete?.call();
        return false;
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        color: selected ? AppColors.accent.withValues(alpha: 0.1) : null,
        child: InkWell(
          onTap: onTap ?? () {
            if (scan.scanMode == 'paired' || scan.scanMode == 'paired_classification') {
              context.push('/paired-result', extra: scan);
            } else {
              context.push('/result', extra: scan);
            }
          },
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ScanImage(
                  path: scan.imageThumbnailPath,
                  width: 64,
                  height: 64,
                  borderRadius: BorderRadius.circular(12),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ScriptTag(script: displayScript, small: true),
                          if (scan.scanMode == 'paired' || scan.scanMode == 'paired_classification')
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.accent.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppColors.accent.withValues(alpha: 0.4), width: 0.8),
                              ),
                              child: Text(
                                '👑 2-Sided',
                                style: AppTypography.body(9, color: AppColors.accent, weight: FontWeight.w700),
                              ),
                            ),
                          if (scan.isStarred)
                            const Icon(Icons.star, size: 14, color: AppColors.accent),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        (scan.notes != null && scan.notes!.isNotEmpty) 
                            ? scan.notes! 
                            : 'Coin ${coinNumber ?? scan.id ?? scan.scannedAt.millisecondsSinceEpoch.toString().substring(8)}',
                        style: AppTypography.body(15, weight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (region?.transliteration != null && region!.transliteration.isNotEmpty)
                        Text(
                          region.transliteration,
                          style: AppTypography.body(13, color: AppColors.textSecondary, weight: FontWeight.w500),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      Text(
                        region?.translation ?? '',
                        style: AppTypography.body(12, color: AppColors.textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        region?.dynastyContext ?? '',
                        style: AppTypography.body(12, color: AppColors.textSecondary)
                            .copyWith(fontStyle: FontStyle.italic),
                      ),
                      Text(
                        DateFormatter.formatScanDate(context, scan.scannedAt),
                        style: AppTypography.body(11, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    ConfidenceBadge(confidence: scan.primaryConfidence),
                    const SizedBox(height: 8),
                    const Icon(Icons.chevron_right, color: AppColors.accent, size: 20),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
