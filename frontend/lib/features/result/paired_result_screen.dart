import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_typography.dart';
import '../../core/models/scan_result.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/history_provider.dart';
import '../../shared/utils/scan_image.dart';
import '../../shared/widgets/app_drawer.dart';
import '../../shared/widgets/confidence_badge.dart';
import '../../shared/widgets/gold_button.dart';
import '../../shared/widgets/ghost_button.dart';

class PairedResultScreen extends ConsumerStatefulWidget {
  const PairedResultScreen({super.key, this.scanResult, this.scanId});

  final ScanResult? scanResult;
  final int? scanId;

  @override
  ConsumerState<PairedResultScreen> createState() => _PairedResultScreenState();
}

class _PairedResultScreenState extends ConsumerState<PairedResultScreen> {
  ScanResult? _scan;
  bool _saved = false;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _scan = widget.scanResult;
    _saved = _scan?.isSaved ?? false;
    if (_scan == null && widget.scanId != null) {
      _loadById(widget.scanId!);
    }
  }

  Future<void> _loadById(int id) async {
    try {
      final loaded = await ref.read(scanRepositoryProvider).getScanById(id);
      if (!mounted) return;
      if (loaded != null) {
        setState(() {
          _scan = loaded;
          _saved = loaded.isSaved;
        });
      } else {
        setState(() => _loadFailed = true);
      }
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _save() async {
    final s = _scan;
    if (s == null) return;
    s.isSaved = true;
    final id = await ref.read(historyProvider.notifier).saveScan(s);
    if (!mounted) return;
    setState(() {
      _saved = true;
      _scan = s.copyWith(id: id, isSaved: true);
    });
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('✅ Saved attribution to history')),
    );
  }

  void _copyAll() {
    final scan = _scan;
    if (scan == null) return;

    final ruler = scan.primaryEra.isNotEmpty ? scan.primaryEra : scan.primaryScript;
    final text = 'NUMIIT Two-Sided Coin Attribution Report\n\n'
        'Identified Ruler: $ruler\n'
        'Dynasty: ${scan.dynastyContext ?? "Unidentified"}\n'
        'Father / Predecessor: ${scan.father ?? "Unknown"}\n'
        'Script: ${scan.primaryScript.isNotEmpty ? scan.primaryScript : "Unknown"}\n'
        'Transliteration: ${scan.transliteration ?? "—"}\n'
        'Translation: ${scan.translation ?? "—"}\n'
        'Attribution Confidence: ${(scan.primaryConfidence * 100).toStringAsFixed(1)}%\n'
        'Disambiguation: ${(scan.disambiguationNote?.isNotEmpty == true) ? scan.disambiguationNote : "None"}\n'
        'Scanned: ${scan.scannedAt.toLocal().toString().split(".")[0]}';

    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Attribution report copied to clipboard')),
    );
  }

  void _showNotesSheet() {
    final controller = TextEditingController(text: _scan?.notes ?? '');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.primaryMid
          : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Research Notes',
              style: AppTypography.display(18),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'Add numismatic observations, provenance, or cabinet number...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () async {
                final newNotes = controller.text.trim();
                setState(() {
                  _scan = _scan?.copyWith(notes: newNotes);
                });
                if (_scan != null) {
                  await ref.read(historyProvider.notifier).saveScan(_scan!);
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save Notes', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    ).whenComplete(controller.dispose);
  }

  @override
  Widget build(BuildContext context) {
    if (_scan == null) {
      if (_loadFailed) {
        return Scaffold(
          appBar: AppBar(title: const Text('Two-Sided')),
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.search_off, size: 48, color: AppColors.textSecondary),
                const SizedBox(height: 12),
                const Text('Scan could not be loaded.'),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => context.canPop() ? context.pop() : context.go('/history'),
                  child: const Text('Go Back'),
                ),
              ],
            ),
          ),
        );
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final scan = _scan!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rulerName = scan.primaryEra.isNotEmpty ? scan.primaryEra : scan.primaryScript;
    final obversePath = scan.imageLocalPath;
    final reversePath = scan.reverseImagePath ?? scan.imageThumbnailPath;

    return Scaffold(
      drawer: const AppNavigationDrawer(),
      appBar: AppBar(
        title: const Text(
          'Two-Sided',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        titleSpacing: 0,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.note_add_outlined),
            tooltip: 'Add Notes',
            onPressed: _showNotesSheet,
          ),
          IconButton(
            icon: const Icon(Icons.copy_all_outlined),
            tooltip: 'Copy Report',
            onPressed: _copyAll,
          ),
          IconButton(
            icon: Icon(
              scan.isStarred ? Icons.star : Icons.star_border,
              color: scan.isStarred ? AppColors.accent : null,
            ),
            tooltip: 'Star Scan',
            onPressed: () async {
              await ref.read(historyProvider.notifier).toggleStar(scan);
              if (!mounted) return;
              setState(() {
                _scan = scan.copyWith(isStarred: !scan.isStarred);
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Share',
            onPressed: () => ref.read(shareServiceProvider).shareResult(scan),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Dual Coin Visualizer (Face & Legend)
            _buildDualCoinViewer(context, obversePath, reversePath, isDark),
            const SizedBox(height: AppSpacing.md),

            // Ruler Identification Hero Card
            _buildRulerHeroCard(rulerName, scan, isDark),
            const SizedBox(height: AppSpacing.md),

            // Genealogical Disambiguation Card
            _buildDisambiguationCard(scan, isDark),
            const SizedBox(height: AppSpacing.md),

            // Top-5 Candidate Predictions Ranking
            _buildCandidateRankingCard(scan, isDark),
            const SizedBox(height: AppSpacing.md),

            // Inscription & Historical Context Card
            _buildHistoricalContextCard(scan, isDark),
            const SizedBox(height: AppSpacing.lg),

            // Bottom Buttons
            SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: GoldButton(
                      label: _saved ? 'Saved' : 'Save',
                      icon: _saved ? Icons.bookmark : Icons.bookmark_border,
                      onTap: _saved ? null : _save,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GhostButton(
                      label: 'New Scan',
                      onTap: () => context.push('/camera'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
  }

  void _openFullscreenViewer(BuildContext context, String path, String title) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            title: Text(
              title,
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
            iconTheme: const IconThemeData(color: Colors.white),
          ),
          body: Center(
            child: InteractiveViewer(
              minScale: 1.0,
              maxScale: 6.0,
              child: ScanImage(path: path),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDualCoinViewer(
    BuildContext context,
    String obvPath,
    String revPath,
    bool isDark,
  ) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    'COIN FLAN FACES',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(11, color: isDark ? Colors.white54 : Colors.black45, weight: FontWeight.w700)
                        .copyWith(letterSpacing: 1.2),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '👑 Two-Sided Match',
                    style: AppTypography.body(10, color: AppColors.accent, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                // Obverse Face
                Expanded(
                  child: GestureDetector(
                    onTap: () => _openFullscreenViewer(
                      context,
                      obvPath,
                      'Obverse: Royal Portrait Face',
                    ),
                    child: Container(
                      height: 160,
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.accent, width: 2),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: ScanImage(
                              path: obvPath,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              height: 160,
                            ),
                          ),
                          Positioned(
                            bottom: 6,
                            left: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '👑 Obverse: Face',
                                style: AppTypography.body(11, color: Colors.white, weight: FontWeight.w700),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                // Reverse Legend
                Expanded(
                  child: GestureDetector(
                    onTap: () => _openFullscreenViewer(
                      context,
                      revPath,
                      'Reverse: Brahmi Legend & Chaitya Hill',
                    ),
                    child: Container(
                      height: 160,
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.tealAccent.shade400, width: 2),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: ScanImage(
                              path: revPath,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              height: 160,
                            ),
                          ),
                          Positioned(
                            bottom: 6,
                            left: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '📜 Reverse: Legend',
                                style: AppTypography.body(11, color: Colors.white, weight: FontWeight.w700),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                'Tap either face to view in full resolution zoom',
                style: AppTypography.body(11, color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRulerHeroCard(String rulerName, ScanResult scan, bool isDark) {
    final isAdmin = ref.watch(authProvider).isAdmin;
    final confPct = (scan.primaryConfidence * 100).toStringAsFixed(1);
    final threshold = scan.threshold ?? 0.40;
    final thresholdPct = (threshold * 100).toStringAsFixed(0);
    final dynasty = (scan.dynastyContext != null && scan.dynastyContext!.isNotEmpty)
        ? scan.dynastyContext!
        : 'Unidentified';
    final father = scan.father ?? 'Unknown';
    final isUnidentified = rulerName == 'No King Found' ||
        rulerName == 'Unknown' ||
        scan.primaryConfidence < threshold;

    if (isUnidentified) {
      return Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF261D1A) : const Color(0xFFFFF3E0),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.amber.shade700.withValues(alpha: 0.6), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade700.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.amber.shade700.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: isDark ? Colors.amber.shade300 : Colors.amber.shade800,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'ATTRIBUTION UNVERIFIED',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body(
                              10,
                              color: isDark ? Colors.amber.shade300 : Colors.amber.shade800,
                              weight: FontWeight.w800,
                            ).copyWith(letterSpacing: 1.0),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (scan.primaryConfidence > 0) ...[
                  const SizedBox(width: 8),
                  ConfidenceBadge(confidence: scan.primaryConfidence),
                ],
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'No Matching Ruler Confirmed',
              style: AppTypography.display(22, weight: FontWeight.bold)
                  .copyWith(color: isDark ? Colors.amber.shade200 : Colors.amber.shade900),
            ),
            const SizedBox(height: 8),
            Text(
              'The coin flan wear or legend clarity does not meet the confidence threshold. NumiIT refrains from guessing uncertain ruler attributions.',
              style: AppTypography.body(13, color: isDark ? Colors.white70 : Colors.black87),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? Colors.black26 : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.shade700.withValues(alpha: 0.2)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _statCellDark('Match Confidence', '$confPct%', isDark)),
                  if (isAdmin) ...[
                    const SizedBox(width: 6),
                    Expanded(child: _statCellDark('Threshold', '$thresholdPct%', isDark)),
                  ],
                  const SizedBox(width: 6),
                  Expanded(child: _statCellDark('Status', 'Below Min', isDark)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryDark, AppColors.primaryMid],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.accent.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.workspace_premium, color: AppColors.accent, size: 16),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'VERIFIED RULER ATTRIBUTION',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.body(10, color: AppColors.accent, weight: FontWeight.w800)
                              .copyWith(letterSpacing: 1.0),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ConfidenceBadge(confidence: scan.primaryConfidence),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            rulerName,
            style: AppTypography.display(26, color: Colors.white, weight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            dynasty,
            style: AppTypography.body(14, color: AppColors.accent, weight: FontWeight.w600),
          ),
          if (father != 'Unknown') ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.family_restroom, color: Colors.white70, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Father: $father',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(13, color: Colors.white70),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _statCell('Accuracy', '$confPct%')),
                if (isAdmin) ...[
                  const SizedBox(width: 6),
                  Expanded(child: _statCell('Threshold', '$thresholdPct% Passed')),
                ],
                const SizedBox(width: 6),
                Expanded(
                  child: _statCell(
                    'Script',
                    scan.primaryScript.isNotEmpty ? scan.primaryScript : 'Unknown',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCellDark(String label, String value, bool isDark) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppTypography.body(13, color: isDark ? Colors.white : Colors.black87, weight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppTypography.body(10, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _statCell(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppTypography.body(13, color: Colors.white, weight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppTypography.body(10, color: Colors.white60),
        ),
      ],
    );
  }

  Widget _buildDisambiguationCard(ScanResult scan, bool isDark) {
    final applied = scan.disambiguationApplied ?? false;
    final rawNote = (scan.disambiguationNote ?? '').trim();
    final threshold = scan.threshold ?? 0.40;
    final isUnidentified = scan.primaryEra == 'No King Found' ||
        scan.primaryEra == 'Unknown' ||
        scan.primaryConfidence < threshold;

    if (!applied && (rawNote.isEmpty || isUnidentified)) {
      return const SizedBox.shrink();
    }

    return Card(
      elevation: applied ? 3 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: applied ? Colors.amber.shade400 : (isDark ? Colors.white12 : Colors.black12),
          width: applied ? 1.5 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  applied ? Icons.verified : Icons.family_restroom,
                  color: applied ? Colors.amber.shade400 : AppColors.accent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ROYAL LINEAGE & FAMILY',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(11, weight: FontWeight.bold)
                        .copyWith(letterSpacing: 1.0),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: applied
                    ? Colors.amber.withValues(alpha: 0.12)
                    : (isDark ? Colors.black26 : Colors.grey.shade100),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: applied ? Colors.amber.withValues(alpha: 0.3) : Colors.transparent,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    applied ? Icons.check_circle_outline : Icons.info_outline,
                    color: applied ? Colors.amber.shade600 : AppColors.accent,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      rawNote,
                      style: AppTypography.body(
                        12,
                        color: applied ? (isDark ? Colors.amber.shade200 : Colors.amber.shade900) : null,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCandidateRankingCard(ScanResult scan, bool isDark) {
    final predictions = scan.eraScores
        .where((p) => p.confidence > 0.0005 && p.className != 'unknown')
        .toList();
    if (predictions.isEmpty) return const SizedBox.shrink();
    final isAdmin = ref.watch(authProvider).isAdmin;
    final threshold = scan.threshold ?? 0.40;
    final thresholdPct = (threshold * 100).toStringAsFixed(0);
    final isUnconfirmed = scan.primaryEra == 'No King Found' ||
        scan.primaryEra == 'Unknown' ||
        scan.primaryConfidence < threshold;

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'CANDIDATE RULER DISTRIBUTION',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(11, color: isDark ? Colors.white54 : Colors.black45, weight: FontWeight.bold)
                        .copyWith(letterSpacing: 0.8),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  isUnconfirmed
                      ? (isAdmin ? 'Unconfirmed (<$thresholdPct%)' : 'Unconfirmed')
                      : 'Top 5',
                  style: AppTypography.body(
                    11,
                    color: isUnconfirmed ? Colors.amber : AppColors.accent,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...predictions.take(5).toList().asMap().entries.map((entry) {
              final rank = entry.key + 1;
              final p = entry.value;
              final isTop = rank == 1;
              final pct = (p.confidence * 100).toStringAsFixed(1);

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isTop ? AppColors.accent : (isDark ? Colors.white12 : Colors.black12),
                                ),
                                child: Text(
                                  '$rank',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isTop ? Colors.black : (isDark ? Colors.white : Colors.black),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  p.era,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.body(
                                    13,
                                    weight: isTop ? FontWeight.bold : FontWeight.w500,
                                    color: isTop ? AppColors.accent : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$pct%',
                          style: AppTypography.body(
                            12,
                            weight: isTop ? FontWeight.bold : FontWeight.w600,
                            color: isTop ? AppColors.accent : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: p.confidence.clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: isDark ? Colors.white10 : Colors.black12,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isTop ? AppColors.accent : (isDark ? Colors.white38 : Colors.black38),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoricalContextCard(ScanResult scan, bool isDark) {
    final hasTranslit =
        scan.transliteration != null && scan.transliteration!.isNotEmpty && scan.transliteration != '—';
    final hasTranslation =
        scan.translation != null && scan.translation!.isNotEmpty && scan.translation != '—';

    if (!hasTranslit && !hasTranslation) {
      return const SizedBox.shrink();
    }

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'EPIGRAPHIC DETAILS',
              style: AppTypography.body(11, color: isDark ? Colors.white54 : Colors.black45, weight: FontWeight.bold)
                  .copyWith(letterSpacing: 1.0),
            ),
            const SizedBox(height: 12),
            if (hasTranslit) ...[
              _detailRow('Legend (IAST)', scan.transliteration!),
              if (hasTranslation) const Divider(height: 16),
            ],
            if (hasTranslation)
              _detailRow('English Translation', scan.translation!),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String title, String content) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTypography.body(11, color: AppColors.textSecondary, weight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(
          content,
          style: AppTypography.body(13, weight: FontWeight.w500),
        ),
      ],
    );
  }
}
