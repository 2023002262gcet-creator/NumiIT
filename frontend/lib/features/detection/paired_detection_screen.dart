import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_typography.dart';
import '../../core/providers/paired_scan_provider.dart';
import '../../core/utils/error_formatter.dart';
import '../../shared/utils/scan_image.dart';
import '../../shared/widgets/gold_button.dart';
import '../../shared/widgets/ghost_button.dart';

class PairedDetectionScreen extends ConsumerStatefulWidget {
  const PairedDetectionScreen({
    super.key,
    required this.obversePath,
    required this.reversePath,
    this.useGenealogy = true,
  });

  final String obversePath;
  final String reversePath;
  final bool useGenealogy;

  @override
  ConsumerState<PairedDetectionScreen> createState() => _PairedDetectionScreenState();
}

class _PairedDetectionScreenState extends ConsumerState<PairedDetectionScreen> {
  bool _started = false;
  bool _obverseLocalFailed = false;
  bool _reverseLocalFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runPairedAnalysis());
  }

  Future<void> _runPairedAnalysis() async {
    if (_started) return;
    _started = true;
    ref.read(pairedScanProcessingProvider.notifier).reset();

    final scan = await ref.read(pairedScanProcessingProvider.notifier).processPairedImages(
      obversePath: widget.obversePath,
      reversePath: widget.reversePath,
      useGenealogy: widget.useGenealogy,
    );

    if (!mounted) return;

    if (scan != null) {
      HapticFeedback.mediumImpact();
      // Wait for the user to tap "View Ruler Result →" instead of auto-navigating.
    } else {
      final err = ref.read(pairedScanProcessingProvider).error;
      final msg = err != null
          ? AppErrorFormatter.snackBarMessage(err, isAdmin: false, action: 'analyze coin')
          : 'Unable to analyze this coin right now. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _navigateToResult() {
    final scan = ref.read(currentPairedScanProvider);
    if (scan != null) {
      context.push('/paired-result', extra: scan);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(pairedScanProcessingProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: const Text('Two-Sided Coin Analysis'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Info Pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome, color: AppColors.accent, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Matching Royal Face & Inscription to Ancient Kings',
                      style: AppTypography.body(12, color: AppColors.accent, weight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Side-by-Side Dual Coin Card
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'COIN PAIR UNDER ANALYSIS',
                      style: AppTypography.body(11, color: isDark ? Colors.white54 : Colors.black45, weight: FontWeight.bold)
                          .copyWith(letterSpacing: 1.2),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        // Obverse Slot
                        Expanded(
                          child: Column(
                            children: [
                              Container(
                                height: 140,
                                decoration: BoxDecoration(
                                  color: Colors.black12,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: AppColors.accent, width: 2),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: ScanImage(
                                  path: (_obverseLocalFailed &&
                                          state.obverseUrl != null &&
                                          state.obverseUrl!.isNotEmpty)
                                      ? state.obverseUrl!
                                      : widget.obversePath,
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  height: 140,
                                  onImageError: () {
                                    if (mounted && !_obverseLocalFailed) {
                                      setState(() => _obverseLocalFailed = true);
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Text('👑 ', style: TextStyle(fontSize: 13)),
                                  Text(
                                    'Obverse (Face)',
                                    style: AppTypography.body(12, weight: FontWeight.w700),
                                  ),
                                ],
                              ),
                              Text(
                                'Royal Portrait',
                                style: AppTypography.body(10, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        // Reverse Slot
                        Expanded(
                          child: Column(
                            children: [
                              Container(
                                height: 140,
                                decoration: BoxDecoration(
                                  color: Colors.black12,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: Colors.tealAccent.shade400, width: 2),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: ScanImage(
                                  path: (_reverseLocalFailed &&
                                          state.reverseUrl != null &&
                                          state.reverseUrl!.isNotEmpty)
                                      ? state.reverseUrl!
                                      : widget.reversePath,
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  height: 140,
                                  onImageError: () {
                                    if (mounted && !_reverseLocalFailed) {
                                      setState(() => _reverseLocalFailed = true);
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Text('📜 ', style: TextStyle(fontSize: 13)),
                                  Text(
                                    'Reverse (Legend)',
                                    style: AppTypography.body(12, weight: FontWeight.w700),
                                  ),
                                ],
                              ),
                              Text(
                                'Brahmi Inscription',
                                style: AppTypography.body(10, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Processing Steps Visualizer
            _buildStepIndicator(
              title: '1. Enhancing Coin Details',
              subtitle: 'Restoring surface relief and lighting across both sides',
              icon: Icons.auto_fix_high,
              isActive: state.step == PairedStep.enhancing,
              isDone: state.step.index > PairedStep.enhancing.index || state.isComplete,
              isDark: isDark,
            ),
            const SizedBox(height: 10),
            _buildStepIndicator(
              title: '2. Identifying Ruler & Dynasty',
              subtitle: 'Comparing royal portrait and Brahmi script with coin database',
              icon: Icons.shield_outlined,
              isActive: state.step == PairedStep.embedding,
              isDone: state.step.index > PairedStep.embedding.index || state.isComplete,
              isDark: isDark,
            ),
            const SizedBox(height: 10),
            _buildStepIndicator(
              title: '3. Reading Inscription & Lineage',
              subtitle: 'Translating Brahmi script and confirming royal lineage',
              icon: Icons.menu_book_outlined,
              isActive: state.step == PairedStep.disambiguating && !state.isComplete,
              isDone: state.isComplete,
              isDark: isDark,
            ),
            const SizedBox(height: AppSpacing.lg),

            // Preliminary attribution preview card if completed
            if (state.isComplete && state.predictedKing != null) ...[
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      AppColors.primaryDark,
                      AppColors.primaryMid,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.accent.withValues(alpha: 0.2),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  border: Border.all(color: AppColors.accent.withValues(alpha: 0.4), width: 1.5),
                ),
                child: Column(
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'IDENTIFIED RULER',
                          style: AppTypography.body(11, color: AppColors.accent, weight: FontWeight.w700)
                              .copyWith(letterSpacing: 1.2),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${(state.confidence * 100).toStringAsFixed(1)}% Confidence',
                            style: AppTypography.body(11, color: AppColors.accent, weight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      state.predictedKing!,
                      style: AppTypography.display(24, color: Colors.white, weight: FontWeight.w800),
                      textAlign: TextAlign.center,
                    ),
                    if (state.father != null && state.father != 'Unknown') ...[
                      const SizedBox(height: 4),
                      Text(
                        'Son of ${state.father}',
                        style: AppTypography.body(13, color: Colors.white70),
                      ),
                    ],
                    if (state.disambiguationApplied) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.verified, color: Colors.amber, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                state.disambiguationNote ?? 'Genealogical Disambiguation Applied',
                                style: AppTypography.body(11, color: Colors.amber),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],

            if (state.inferenceSeconds != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  'Attribution completed in ${state.inferenceSeconds!.toStringAsFixed(2)}s',
                  style: AppTypography.body(12, color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ),

            const SizedBox(height: AppSpacing.md),
            if (state.error != null && !state.isProcessing) ...[
              GoldButton(
                label: 'Retry Coin Analysis',
                icon: Icons.refresh,
                onTap: () {
                  setState(() => _started = false);
                  _runPairedAnalysis();
                },
              ),
            ] else ...[
              GoldButton(
                label: state.isComplete ? 'View Ruler Result →' : 'Analyzing Coin Faces...',
                onTap: state.isComplete ? _navigateToResult : null,
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Center(
              child: GhostButton(
                label: 'Cancel / Retake',
                light: false,
                onTap: () => context.pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepIndicator({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isActive,
    required bool isDone,
    required bool isDark,
  }) {
    Color borderColor;
    Color iconColor;
    Widget leadingWidget;

    if (isDone) {
      borderColor = AppColors.successGreen;
      iconColor = AppColors.successGreen;
      leadingWidget = const Icon(Icons.check_circle, color: AppColors.successGreen, size: 22);
    } else if (isActive) {
      borderColor = AppColors.accent;
      iconColor = AppColors.accent;
      leadingWidget = const SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.accent),
      );
    } else {
      borderColor = isDark ? Colors.white12 : Colors.black12;
      iconColor = isDark ? Colors.white30 : Colors.black26;
      leadingWidget = Icon(icon, color: iconColor, size: 22);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isActive
            ? AppColors.accent.withValues(alpha: 0.08)
            : (isDark ? AppColors.primaryMid : Colors.white),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? AppColors.accent : borderColor,
          width: isActive ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        children: [
          leadingWidget,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.body(13, weight: isActive ? FontWeight.w700 : FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.body(11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
