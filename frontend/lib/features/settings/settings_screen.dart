import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/database/db_helper.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/history_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/api_service.dart';
import '../../core/services/dio_client.dart';
import '../../shared/widgets/web_footer.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  String _maskMobile(String mobile) {
    if (mobile.length < 8) return mobile;
    final prefix = mobile.length > 5 ? mobile.substring(0, 5) : mobile.substring(0, 3);
    final suffix = mobile.substring(mobile.length - 3);
    return '$prefix*****$suffix';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final history = ref.watch(historyProvider);
    final auth = ref.watch(authProvider);
    final isAdmin = auth.isAuthenticated && auth.isAdmin;
    final isWide = MediaQuery.sizeOf(context).width > 600;

    return Scaffold(
      body: ListView(
        children: [
          // 1. User Profile Card with Role Badge
          _profileCard(context, ref, auth),

          // 2. Language Preferences
          _section(AppLocalizations.of(context)?.language ?? 'Language'),
          ListTile(
            title: Text(AppLocalizations.of(context)?.appLanguage ?? 'App Language'),
            subtitle: Text(settings.locale.languageCode),
            trailing: DropdownButton<String>(
              value: settings.locale.languageCode,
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

          // 3. Appearance & Camera Settings
          _section(AppLocalizations.of(context)?.appearance ?? 'Appearance'),
          SwitchListTile(
            title: Text(AppLocalizations.of(context)?.gridOverlay ?? 'Grid overlay (camera)'),
            value: settings.gridOverlay,
            onChanged: (v) => ref.read(settingsProvider.notifier).setGridOverlay(v),
          ),
          ListTile(
            title: Text(AppLocalizations.of(context)?.theme ?? 'Theme'),
            trailing: DropdownButton<AppThemeMode>(
              value: settings.themeMode,
              items: [
                DropdownMenuItem(value: AppThemeMode.light, child: Text(AppLocalizations.of(context)?.light ?? 'Light')),
                DropdownMenuItem(value: AppThemeMode.dark, child: Text(AppLocalizations.of(context)?.dark ?? 'Dark')),
                DropdownMenuItem(value: AppThemeMode.system, child: Text(AppLocalizations.of(context)?.system ?? 'System')),
              ],
              onChanged: (m) {
                if (m != null) ref.read(settingsProvider.notifier).setThemeMode(m);
              },
            ),
          ),

          // 4. Local Storage
          _section(AppLocalizations.of(context)?.storage ?? 'Storage'),
          ListTile(
            title: Text(AppLocalizations.of(context)?.savedScans ?? 'Saved scans'),
            subtitle: Text('${history.totalScans} ${AppLocalizations.of(context)?.items ?? "items"}'),
          ),
          ListTile(
            title: Text(AppLocalizations.of(context)?.clearAllHistory ?? 'Clear All History'),
            textColor: Colors.redAccent,
            onTap: () => _confirmClear(context, ref),
          ),

          // 5. System Administration (Strictly Admin-Only)
          if (isAdmin) ...[
            _section('System Administration (Admin Only)'),
            ListTile(
              leading: const Icon(Icons.dns_outlined, color: Colors.amber),
              title: const Text('Backend Server Address'),
              subtitle: Text(ref.watch(activeBaseUrlProvider)),
              trailing: IconButton(
                tooltip: 'Change Server IP',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _showServerAddressDialog(context, ref),
              ),
            ),
            ref.watch(backendHealthProvider).when(
                  data: (health) => ListTile(
                    leading: Icon(
                      health.status == 'ok' ? Icons.cloud_done : Icons.cloud_off,
                      color: health.status == 'ok' ? Colors.green : Colors.red,
                    ),
                    title: const Text('Server Health & Connectivity'),
                    subtitle: Text(
                      health.status == 'ok'
                          ? 'Online (Connected to server)'
                          : 'Offline (Cannot reach server)',
                      style: TextStyle(
                        color: health.status == 'ok' ? Colors.green : Colors.red,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: IconButton(
                      tooltip: 'Test Connection',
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
                    title: Text('Server Status'),
                    subtitle: Text('Checking connection...'),
                  ),
                  error: (error, _) => ListTile(
                    leading: const Icon(Icons.cloud_off, color: Colors.red),
                    title: const Text('Server Status'),
                    subtitle: const Text(
                      'Offline — Verify backend address and port',
                      style: TextStyle(color: Colors.red),
                    ),
                    trailing: IconButton(
                      tooltip: 'Retry',
                      icon: const Icon(Icons.refresh),
                      onPressed: () => ref.invalidate(backendHealthProvider),
                    ),
                  ),
                ),
            ListTile(
              leading: const Icon(Icons.memory_outlined, color: Colors.amber),
              title: Text(AppLocalizations.of(context)?.mlModel ?? 'ML Models'),
              subtitle: const Text('Hosted on backend server — view status in Admin Console'),
            ),
            ref.watch(thresholdsProvider).when(
                  data: (t) => ListTile(
                    leading: const Icon(Icons.tune, color: Colors.amber),
                    title: const Text('Confidence Thresholds'),
                    subtitle: Text(
                      'Coin: ${((t['coin_threshold'] ?? 0.40) * 100).round()}% · Two-Sided: ${((t['paired_threshold'] ?? 0.40) * 100).round()}%',
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () => context.push('/admin-dashboard'),
                  ),
                  loading: () => const ListTile(
                    leading: Icon(Icons.tune, color: Colors.amber),
                    title: Text('Confidence Thresholds'),
                    subtitle: Text('Loading...'),
                  ),
                  error: (_, __) => ListTile(
                    leading: const Icon(Icons.tune, color: Colors.amber),
                    title: const Text('Confidence Thresholds'),
                    subtitle: const Text('Unable to load — tap to manage in Admin Console'),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () => context.push('/admin-dashboard'),
                  ),
                ),
            ListTile(
              leading: const Icon(Icons.table_chart_outlined, color: Colors.amber),
              title: Text(AppLocalizations.of(context)?.exportAsCsv ?? 'Export Scans as CSV'),
              onTap: () => ref.read(shareServiceProvider).exportCsv(history.scans),
            ),
            ListTile(
              leading: const Icon(Icons.data_object_outlined, color: Colors.amber),
              title: Text(AppLocalizations.of(context)?.exportAsJson ?? 'Export Scans as JSON'),
              onTap: () => ref.read(shareServiceProvider).exportJson(history.scans),
            ),
            ListTile(
              leading: const Icon(Icons.admin_panel_settings, color: Colors.amber),
              title: Text(AppLocalizations.of(context)?.adminConsole ?? 'Admin Console'),
              subtitle: Text(AppLocalizations.of(context)?.accessDashboards ?? 'Access user, scan & diagnostics dashboards'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => context.push('/admin-dashboard'),
            ),
          ],

          // 6. About Section
          _section(AppLocalizations.of(context)?.about ?? 'About'),
          ListTile(
            title: Text(AppLocalizations.of(context)?.version ?? 'Application Version'),
            subtitle: const Text('v1.0.0 · NumiIT'),
          ),
          ListTile(
            title: Text(AppLocalizations.of(context)?.credits ?? 'Credits & Research'),
            subtitle: Text(
              AppLocalizations.of(context)?.creditsDesc ??
                  'Numismatic AI research — Ancient Indian coin inscriptions and epigraphical analysis.',
              style: AppTypography.body(12, color: AppColors.textSecondary),
            ),
          ),
          if (isWide) const WebFooter() else const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _profileCard(BuildContext context, WidgetRef ref, AuthState auth) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final displayName = auth.displayName ?? 'Researcher';
    final displayContact = auth.mobileNumber != null && auth.mobileNumber!.isNotEmpty
        ? _maskMobile(auth.mobileNumber!)
        : (auth.email ?? '');

    return Card(
      margin: const EdgeInsets.all(16),
      color: isDark ? AppColors.primaryMid : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.08),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: auth.isAdmin ? Colors.amber : AppColors.accent,
              foregroundColor: AppColors.primaryDark,
              child: Text(
                displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U',
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(
                      16,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                      weight: FontWeight.bold,
                    ),
                  ),
                  if (displayContact.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      displayContact,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body(
                        12,
                        color: isDark ? Colors.white60 : AppColors.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: auth.isAdmin
                          ? Colors.amber.withValues(alpha: 0.16)
                          : AppColors.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: auth.isAdmin ? Colors.amber : AppColors.accent,
                        width: 1,
                      ),
                    ),
                    child: Text(
                      auth.isAdmin ? 'Admin' : 'Researcher',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: auth.isAdmin ? Colors.amber : AppColors.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.redAccent,
                side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.7)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                minimumSize: const Size(0, 36),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                await ref.read(authProvider.notifier).logout();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Logged out successfully')),
                  );
                  context.go('/login');
                }
              },
              child: const Text('Log Out', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: AppTypography.body(12, color: AppColors.textSecondary, weight: FontWeight.w600),
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)?.clearAllHistoryConfirm ?? 'Clear all history?'),
        content: Text(AppLocalizations.of(context)?.cannotBeUndone ?? 'This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(context)?.clear ?? 'Clear', style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(historyProvider.notifier).clearAll();
      await DbHelper.instance.clearAll();
    }
  }

  void _showServerAddressDialog(BuildContext context, WidgetRef ref) {
    final current = getEffectiveBaseUrl();
    final controller = TextEditingController(text: current);

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Configure Backend Server URL'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter the backend URL reachable from this device:',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: 'https://your-backend.example/api/v1',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                prefixIcon: const Icon(Icons.lan_outlined),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Include the scheme, host, port if needed, and /api/v1 path.',
              style: TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              sharedPrefs.remove('custom_backend_url');
              final defUrl = getEffectiveBaseUrl();
              ref.read(dioClientProvider).setBaseUrl(defUrl);
              ref.read(activeBaseUrlProvider.notifier).state = defUrl;
              ref.invalidate(backendHealthProvider);
              Navigator.pop(ctx);
            },
            child: const Text('Reset Default'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: AppColors.primaryDark),
            onPressed: () {
              var newUrl = controller.text.trim();
              if (newUrl.isNotEmpty) {
                if (!newUrl.startsWith('http://') && !newUrl.startsWith('https://')) {
                  newUrl = 'http://$newUrl';
                }
                if (!newUrl.contains('/api/v1')) {
                  newUrl = newUrl.endsWith('/') ? '${newUrl}api/v1' : '$newUrl/api/v1';
                }
                sharedPrefs.setString('custom_backend_url', newUrl);
                ref.read(dioClientProvider).setBaseUrl(newUrl);
                ref.read(activeBaseUrlProvider.notifier).state = newUrl;
                ref.invalidate(backendHealthProvider);
              }
              Navigator.pop(ctx);
            },
            child: const Text('Save & Connect'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }
}
