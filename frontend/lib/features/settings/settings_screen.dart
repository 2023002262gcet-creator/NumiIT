import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/history_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/api_service.dart';
import '../../shared/widgets/web_footer.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final history = ref.watch(historyProvider);
    final mlService = ref.watch(mlServiceProvider);
    final isWide = MediaQuery.sizeOf(context).width > 600;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Settings',
          style: AppTypography.display(20,
              color: isDark ? Colors.white : AppColors.textPrimary),
        ),
        backgroundColor: isDark ? AppColors.primaryDark : AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListView(
        children: [
          _profileCard(context, ref),

          // ──────────── Language ────────────
          _section('Language'),
          ListTile(
            leading: const Icon(Icons.language_outlined),
            title: const Text('App Language'),
            subtitle: Text(_localeName(settings.locale.languageCode)),
            trailing: DropdownButton<String>(
              value: settings.locale.languageCode,
              underline: const SizedBox.shrink(),
              borderRadius: BorderRadius.circular(12),
              items: const [
                DropdownMenuItem(value: 'en', child: Text('English')),
                DropdownMenuItem(value: 'hi', child: Text('हिन्दी')),
                DropdownMenuItem(value: 'gu', child: Text('ગુજરાતી')),
              ],
              onChanged: (code) {
                if (code != null) {
                  ref.read(settingsProvider.notifier).setLocale(Locale(code));
                }
              },
            ),
          ),

          // ──────────── Appearance ────────────
          _section('Appearance'),
          SwitchListTile(
            secondary: const Icon(Icons.grid_on_outlined),
            title: const Text('Grid overlay (camera)'),
            value: settings.gridOverlay,
            onChanged: (v) =>
                ref.read(settingsProvider.notifier).setGridOverlay(v),
          ),
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Theme'),
            subtitle: Text(_themeLabel(settings.themeMode)),
            trailing: DropdownButton<AppThemeMode>(
              value: settings.themeMode,
              underline: const SizedBox.shrink(),
              borderRadius: BorderRadius.circular(12),
              items: const [
                DropdownMenuItem(
                    value: AppThemeMode.light, child: Text('Light')),
                DropdownMenuItem(
                    value: AppThemeMode.dark, child: Text('Dark')),
                DropdownMenuItem(
                    value: AppThemeMode.system, child: Text('System')),
              ],
              onChanged: (m) {
                if (m != null) {
                  ref.read(settingsProvider.notifier).setThemeMode(m);
                }
              },
            ),
          ),

          // ──────────── Detection ────────────
          _section('Detection'),
          ListTile(
            leading: const Icon(Icons.tune_outlined),
            title: const Text('Confidence threshold'),
            subtitle: Text('${(settings.confidenceThreshold * 100).round()}%'),
            trailing: SizedBox(
              width: 160,
              child: Slider(
                value: settings.confidenceThreshold,
                min: 0.4,
                max: 0.95,
                divisions: 11,
                label: '${(settings.confidenceThreshold * 100).round()}%',
                activeColor: AppColors.accent,
                onChanged: (v) => ref
                    .read(settingsProvider.notifier)
                    .setConfidenceThreshold(v),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.memory_outlined),
            title: const Text('ML Model'),
            subtitle: Text('${mlService.modelName} v${mlService.modelVersion}'),
          ),

          // ──────────── Backend ────────────
          _section('Backend'),
          ref.watch(backendHealthProvider).when(
                data: (health) => ListTile(
                  leading: Icon(
                    health.status == 'ok'
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_off_outlined,
                    color: health.status == 'ok'
                        ? AppColors.successGreen
                        : Colors.orangeAccent,
                  ),
                  title: const Text('API connection'),
                  subtitle: Text(
                    'Backend status: ${health.status}',
                    style: TextStyle(
                      color: health.status == 'ok'
                          ? AppColors.successGreen
                          : Colors.orangeAccent,
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Refresh',
                    icon: const Icon(Icons.refresh),
                    onPressed: () => ref.invalidate(backendHealthProvider),
                  ),
                ),
                loading: () => const ListTile(
                  leading: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  title: Text('API connection'),
                  subtitle: Text('Checking backend…'),
                ),
                error: (error, _) => ListTile(
                  leading: const Icon(Icons.cloud_off_outlined,
                      color: Colors.redAccent),
                  title: const Text('API connection'),
                  subtitle: Text(
                    'Offline – ${error.toString()}',
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                  trailing: IconButton(
                    tooltip: 'Retry',
                    icon: const Icon(Icons.refresh),
                    onPressed: () => ref.invalidate(backendHealthProvider),
                  ),
                ),
              ),

          // ──────────── Storage ────────────
          _section('Storage'),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Saved scans'),
            subtitle: history.isLoading
                ? const Text('Loading…')
                : Text('${history.totalScans} item${history.totalScans == 1 ? '' : 's'}'),
            trailing: history.isLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
            title: const Text('Clear All History'),
            textColor: Colors.redAccent,
            onTap: () => _confirmClear(context, ref),
          ),

          // ──────────── Export ────────────
          _section('Export'),
          ListTile(
            leading: const Icon(Icons.table_chart_outlined),
            title: const Text('Export as CSV'),
            subtitle: const Text('Share scan history as CSV text'),
            onTap: () => ref.read(shareServiceProvider).exportCsv(history.scans),
          ),
          ListTile(
            leading: const Icon(Icons.data_object_outlined),
            title: const Text('Export as JSON'),
            subtitle: const Text('Share scan history as JSON'),
            onTap: () => ref.read(shareServiceProvider).exportJson(history.scans),
          ),

          // ──────────── About ────────────
          _section('About'),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Version'),
            subtitle: Text('v1.0.0 · NumiIT'),
          ),
          ListTile(
            leading: const Icon(Icons.people_outline),
            title: const Text('Credits'),
            subtitle: Text(
              'Numismatic AI research — Indian coin inscriptions',
              style: AppTypography.body(12, color: AppColors.textSecondary),
            ),
          ),

          if (isWide)
            const WebFooter()
          else
            const SizedBox(height: 72),
        ],
      ),
    );
  }

  String _localeName(String code) {
    switch (code) {
      case 'hi':
        return 'हिन्दी';
      case 'gu':
        return 'ગુજરાતી';
      default:
        return 'English';
    }
  }

  String _themeLabel(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.light:
        return 'Light';
      case AppThemeMode.dark:
        return 'Dark';
      case AppThemeMode.system:
        return 'System default';
    }
  }

  Widget _profileCard(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);

    return Card(
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: auth.isAuthenticated
            ? Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.primaryDark,
                    child: Text(
                      auth.displayName?.isNotEmpty == true
                          ? auth.displayName![0].toUpperCase()
                          : 'U',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          auth.displayName ?? 'Researcher',
                          style:
                              AppTypography.body(15, weight: FontWeight.bold),
                        ),
                        Text(
                          auth.email ?? '',
                          style: AppTypography.body(11,
                              color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.successGreen.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Authenticated',
                            style: AppTypography.body(10,
                                color: AppColors.successGreen,
                                weight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                    ),
                    onPressed: () async {
                      await ref.read(authProvider.notifier).logout();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Logged out successfully')),
                        );
                        context.go('/home');
                      }
                    },
                    child: const Text('Log Out'),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor:
                            AppColors.accent.withValues(alpha: 0.2),
                        foregroundColor: AppColors.accent,
                        child: const Icon(Icons.person_outline, size: 24),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Guest Researcher',
                              style: AppTypography.body(15,
                                  weight: FontWeight.bold),
                            ),
                            Text(
                              'Log in to sync your scan history',
                              style: AppTypography.body(11,
                                  color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accent,
                            foregroundColor: AppColors.primaryDark,
                            padding:
                                const EdgeInsets.symmetric(vertical: 10),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () =>
                              context.push('/login', extra: '/settings'),
                          child: Text('Sign In',
                              style: AppTypography.body(12,
                                  weight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.accent,
                            side: const BorderSide(color: AppColors.accent),
                            padding:
                                const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () => context.push(
                            '/login',
                            extra: {'redirect': '/settings', 'tab': 1},
                          ),
                          child: Text('Register',
                              style: AppTypography.body(12,
                                  weight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        title.toUpperCase(),
        style: AppTypography.body(11,
            color: AppColors.textSecondary, weight: FontWeight.w700),
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Clear all history?'),
        content: const Text(
            'This will permanently delete all your scan records. This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (ok == true) {
      // FIXED: Only call historyProvider.clearAll() — it already handles
      // user-scoped deletion internally. Calling DbHelper.instance.clearAll()
      // separately would delete ALL users' data (data-loss bug).
      await ref.read(historyProvider.notifier).clearAll();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('History cleared successfully'),
            backgroundColor: AppColors.successGreen,
          ),
        );
      }
    }
  }
}
