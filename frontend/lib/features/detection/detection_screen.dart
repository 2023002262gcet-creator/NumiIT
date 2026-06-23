import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_typography.dart';
import '../../core/providers/history_provider.dart';
import '../../core/providers/scan_provider.dart';
import '../../shared/widgets/ghost_button.dart';
import '../../shared/widgets/gold_button.dart';
import 'widgets/bounding_box_overlay.dart';
import 'widgets/detection_card.dart';
import 'widgets/era_confidence_panel.dart';
import 'widgets/processing_steps.dart';

class DetectionScreen extends ConsumerStatefulWidget {
  const DetectionScreen({
    super.key,
    this.imagePath = '',
    this.imagePaths,
    this.scanMode = 'coin',
  });

  final String imagePath;
  final List<String>? imagePaths;
  final String scanMode;

  @override
  ConsumerState<DetectionScreen> createState() => _DetectionScreenState();
}

class _DetectionScreenState extends ConsumerState<DetectionScreen> {
  String? _activePath;
  final int _queueIndex = 0;
  bool _started = false;

  List<String> get _paths {
    if (widget.imagePaths != null && widget.imagePaths!.isNotEmpty) {
      return widget.imagePaths!;
    }
    if (widget.imagePath.isNotEmpty) return [widget.imagePath];
    return [];
  }

  @override
  void initState() {
    super.initState();
    _activePath = _paths.isNotEmpty ? _paths.first : null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _runAnalysis());
  }

  Future<void> _runAnalysis() async {
    if (_started || _activePath == null) return;
    _started = true;
    ref.read(scanProcessingProvider.notifier).reset();
    final modeEnum =
        widget.scanMode == 'character' ? ScanMode.character : ScanMode.coin;
    final scan = await ref
        .read(scanProcessingProvider.notifier)
        .processImage(_activePath!, mode: modeEnum);

    if (!mounted) return;

    final state = ref.read(scanProcessingProvider);
    if (scan == null && state.regions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No inscription detected')),
      );
      return;
    }

    if (state.regions.every((r) => r.confidence < 0.6)) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Low confidence'),
          content: const Text(
            'Low confidence detected. Results may be inaccurate. Proceed or retake?',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Retake')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Proceed')),
          ],
        ),
      );
      if (proceed != true && mounted) {
        context.pop();
      }
    }

    if (scan != null) {
      HapticFeedback.mediumImpact();
    }
  }

  void _translate() {
    final scan = ref.read(currentScanProvider);
    if (scan != null) {
      context.pushReplacement('/result', extra: scan);
    }
  }

  Widget _buildScriptSummary(ScanProcessingState processing) {
    final readableRegions =
        processing.regions.where((region) => region.glyphCount > 0).toList();
    final primary = readableRegions.isEmpty
        ? null
        : readableRegions.reduce(
            (a, b) => a.confidence >= b.confidence ? a : b,
          );
    final confidence = primary?.confidence ?? 0.0;
    final confidenceColor = confidence >= 0.8
        ? AppColors.successGreen
        : confidence >= 0.6
            ? AppColors.warningOrange
            : Colors.red.shade600;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.brahmiBlue.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.brahmiBlue.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.translate_rounded,
              color: AppColors.brahmiBlue,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  primary == null
                      ? 'No script confidently detected'
                      : '${primary.scriptName} detected',
                  style: AppTypography.body(15, weight: FontWeight.bold),
                ),
                const SizedBox(height: 3),
                Text(
                  readableRegions.isEmpty
                      ? 'Try a sharper close-up of the inscription.'
                      : '${readableRegions.length} readable ${readableRegions.length == 1 ? 'sign' : 'signs'} found',
                  style: AppTypography.body(
                    12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${(confidence * 100).round()}%',
            style: AppTypography.body(
              14,
              color: confidenceColor,
              weight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final processing = ref.watch(scanProcessingProvider);
    final paths = _paths;
    final isScriptScan = widget.scanMode == 'character';

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title:
            Text(isScriptScan ? 'Identifying Script' : 'Analyzing Inscription'),
      ),
      body: _activePath == null
          ? const Center(child: Text('No image provided'))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (paths.length > 1)
                    Text(
                      'Batch ${_queueIndex + 1} of ${paths.length}',
                      style: AppTypography.body(12,
                          color: AppColors.textSecondary),
                    ),
                  BoundingBoxOverlay(
                    imagePath: _activePath!,
                    regions: processing.regions,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  ProcessingSteps(
                    currentStep: processing.step,
                    isComplete: processing.isComplete,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (isScriptScan && processing.isComplete)
                    _buildScriptSummary(processing)
                  else
                    ...processing.regions.asMap().entries.map(
                          (e) => DetectionCard(
                            region: e.value,
                            delayMs: e.key * 80,
                          ),
                        ),
                  if (processing.eraScores.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    EraConfidencePanel(eraScores: processing.eraScores),
                  ],
                  if (processing.inferenceSeconds != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Analysis complete in ${processing.inferenceSeconds!.toStringAsFixed(1)}s',
                        style: AppTypography.body(12,
                            color: AppColors.textSecondary),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  const SizedBox(height: AppSpacing.lg),
                  GoldButton(
                    label: isScriptScan
                        ? 'View Script Result'
                        : 'Translate All Regions →',
                    onTap: processing.isComplete ? _translate : null,
                  ),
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
}
