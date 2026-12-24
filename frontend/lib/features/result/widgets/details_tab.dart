import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/models/scan_result.dart';
import '../../../core/models/era_score.dart';
import '../../../core/providers/auth_provider.dart';
import '../../detection/widgets/era_confidence_panel.dart';

class DetailsTab extends ConsumerWidget {
  const DetailsTab({super.key, required this.scan});

  final ScanResult scan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAdmin = ref.watch(authProvider).isAdmin;

    final primaryScore = scan.eraScores.firstWhere(
      (e) => e.isPrimary,
      orElse: () => scan.eraScores.isNotEmpty
          ? scan.eraScores.first
          : const EraScore(era: 'No King Found', className: 'unknown', confidence: 0.0, isPrimary: false),
    );

    final threshold = scan.threshold ?? 0.30;
    final thresholdPct = (threshold * 100).round();

    final isUnidentified = scan.primaryEra == 'No King Found' ||
        scan.primaryEra == 'No Brahmi Found' ||
        scan.primaryEra == 'Unknown' ||
        primaryScore.className == 'unknown' ||
        scan.primaryConfidence < threshold;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. Direct Alert if Unidentified or Low Confidence
        if (isUnidentified) ...[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF261D1A) : const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.amber.shade700.withValues(alpha: 0.5),
                width: 1.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.person_off_rounded, color: Colors.amber.shade700, size: 26),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'No Matching Ruler Confirmed',
                        style: AppTypography.display(17, weight: FontWeight.bold)
                            .copyWith(color: isDark ? Colors.amber.shade200 : Colors.amber.shade900),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'This coin could not be matched reliably to any known ruler in the database. Try a clearer, well-lit image focusing on the inscription margin.',
                  style: AppTypography.body(13, color: isDark ? Colors.white70 : Colors.black87),
                ),
                const SizedBox(height: 14),
                // Exact Confidence vs Threshold display
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.black26 : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.amber.shade700.withValues(alpha: 0.2)),
                  ),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        scan.primaryConfidence > 0
                            ? 'Ruler Confidence: ${(scan.primaryConfidence * 100).round()}%'
                            : 'Ruler Match: Unconfirmed',
                        style: AppTypography.body(
                          13,
                          color: isDark ? Colors.white : AppColors.textPrimary,
                          weight: FontWeight.bold,
                        ),
                      ),
                      if (isAdmin)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade700.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Required Threshold: $thresholdPct%',
                            style: AppTypography.body(
                              11,
                              color: isDark ? Colors.amber.shade300 : Colors.amber.shade800,
                              weight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ] else ...[
          // 2. Verified Ruler Card (Clean & Easy to Read)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF1E2648), const Color(0xFF151B38)]
                    : [const Color(0xFFF0F4FF), const Color(0xFFE6EDFF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.4),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'CONFIRMED RULER',
                        style: AppTypography.body(11, color: AppColors.accent, weight: FontWeight.bold),
                      ),
                    ),
                    Text(
                      '${(primaryScore.confidence * 100).round()}% Confidence',
                      style: AppTypography.body(12, color: AppColors.accent, weight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  primaryScore.era,
                  style: AppTypography.display(24, weight: FontWeight.bold),
                ),
                if (primaryScore.dynasty != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    primaryScore.dynasty!,
                    style: AppTypography.body(13, color: AppColors.accent, weight: FontWeight.w600),
                  ),
                ],
                if (primaryScore.father != null && primaryScore.father != 'Unknown') ...[
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(Icons.family_restroom, size: 16, color: AppColors.textSecondary),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Father / Predecessor: ${primaryScore.father}',
                          style: AppTypography.body(13, color: isDark ? Colors.white70 : Colors.black87),
                        ),
                      ),
                    ],
                  ),
                ],
                const Divider(height: 24, thickness: 1),
                // Threshold & Confidence Bar
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'Identification Certainty',
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body(12, color: AppColors.textSecondary),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (isAdmin)
                          Text('Threshold: $thresholdPct%', style: AppTypography.body(11, color: AppColors.textSecondary)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: primaryScore.confidence.clamp(0.0, 1.0),
                        minHeight: 8,
                        backgroundColor: isDark ? Colors.white12 : Colors.black12,
                        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.accent),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],

        // 3. Detected Inscription & Transliteration Card
        if (scan.regions.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? AppColors.primaryMid.withValues(alpha: 0.5) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.08),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Detected Inscription Characters',
                  style: AppTypography.body(12, color: AppColors.textSecondary, weight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 106,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: scan.regions.length,
                    itemBuilder: (context, index) {
                      final region = scan.regions[index];
                      final charText = region.fontChar.isNotEmpty
                          ? region.fontChar
                          : (region.originalText.isNotEmpty ? region.originalText : '?');
                      return Container(
                        width: 78,
                        margin: const EdgeInsets.only(right: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.accent.withValues(alpha: 0.2)),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              charText,
                              style: AppTypography.script(24,
                                  color: AppColors.accent, useCustomFont: region.fontChar.isNotEmpty),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              region.transliteration,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body(
                                12,
                                color: isDark ? Colors.white : AppColors.textPrimary,
                                weight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${(region.confidence * 100).round()}%',
                              style: AppTypography.body(
                                10,
                                color: isDark ? Colors.white60 : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                if (primaryScore.transliteration != null && primaryScore.transliteration!.isNotEmpty) ...[
                  const Divider(height: 24),
                  Text(
                    'Legend Formula (IAST):',
                    style: AppTypography.body(11, color: AppColors.textSecondary, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    primaryScore.transliteration!,
                    style: AppTypography.body(14, weight: FontWeight.bold),
                  ),
                ],
                if (primaryScore.translation != null && primaryScore.translation!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'English Translation:',
                    style: AppTypography.body(11, color: AppColors.textSecondary, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '“${primaryScore.translation!}”',
                    style: AppTypography.body(13, color: isDark ? Colors.amber.shade200 : AppColors.primaryMid, weight: FontWeight.w500),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],

        // 4. Candidate Distribution
        if (scan.eraScores.isNotEmpty)
          EraConfidencePanel(
            eraScores: scan.eraScores,
            compact: false,
          ),
      ],
    );
  }
}
