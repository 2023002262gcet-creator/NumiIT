import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../l10n/app_localizations.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_typography.dart';
import '../../core/providers/history_provider.dart';
import '../../core/providers/scan_provider.dart';
import '../../core/utils/error_formatter.dart';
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
  int _queueIndex = 0;
  bool _started = false;
  bool _localImageFailed = false;
  bool _remoteImageFailed = false;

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
    final modeEnum = widget.scanMode == 'character' ? ScanMode.character : ScanMode.coin;
    final scan = await ref
        .read(scanProcessingProvider.notifier)
        .processImage(_activePath!, mode: modeEnum);

    if (!mounted) return;

    final state = ref.read(scanProcessingProvider);
    if (scan == null && state.regions.isEmpty) {
      final msg = state.error != null
          ? AppErrorFormatter.snackBarMessage(state.error!, isAdmin: false, action: 'analyze coin')
          : 'No inscription detected';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
      return;
    }

    if (scan != null) {
      HapticFeedback.mediumImpact();
    }
  }

  void _translate() {
    final scan = ref.read(currentScanProvider);
    if (scan != null) {
      context.push('/result', extra: scan);
    }
  }

  @override
  Widget build(BuildContext context) {
    final processing = ref.watch(scanProcessingProvider);
    final paths = _paths;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: Text(AppLocalizations.of(context)?.analyzingInscription ?? 'Analyzing Inscription'),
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
                      'Batch ${ _queueIndex + 1} of ${paths.length}',
                      style: AppTypography.body(12, color: AppColors.textSecondary),
                    ),
                  Builder(
                    builder: (_) {
                      final remotePath = ref.watch(currentScanProvider)?.imageLocalPath ?? '';
                      final hasRemote = remotePath.startsWith('http://') || remotePath.startsWith('https://');
                      final showingRemote = _localImageFailed && hasRemote && !_remoteImageFailed;
                      final displayPath = showingRemote ? remotePath : _activePath!;
                      return BoundingBoxOverlay(
                        key: ValueKey(displayPath),
                        imagePath: displayPath,
                        regions: processing.regions,
                        onImageError: () {
                          if (!mounted) return;
                          if (showingRemote) {
                            if (!_remoteImageFailed) {
                              setState(() => _remoteImageFailed = true);
                            }
                          } else {
                            if (!_localImageFailed) {
                              setState(() => _localImageFailed = true);
                            }
                          }
                        },
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  ProcessingSteps(
                    currentStep: processing.step,
                    isComplete: processing.isComplete,
                  ),
                  const SizedBox(height: AppSpacing.md),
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
                        style: AppTypography.body(12, color: AppColors.textSecondary),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  const SizedBox(height: AppSpacing.lg),
                  GoldButton(
                    label: (processing.isComplete &&
                            processing.regions.isEmpty &&
                            processing.eraScores.isEmpty)
                        ? 'Retake'
                        : (processing.regions.isEmpty
                            ? 'View Unknown Result →'
                            : '${AppLocalizations.of(context)?.translateAllRegions ?? "Translate All Regions"} →'),
                    onTap: processing.isComplete 
                        ? () {
                            if (processing.regions.isEmpty &&
                                processing.eraScores.isEmpty) {
                              context.pop();
                            } else {
                              _translate();
                            }
                          }
                        : null,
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
