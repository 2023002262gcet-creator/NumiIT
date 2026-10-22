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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final history = ref.watch(historyProvider);
    final auth = ref.watch(authProvider);
    final isAdmin = auth.isAuthenticated && auth.role == 'admin';
    final isWide = MediaQuery.sizeOf(context).width > 600;

    return Scaffold(
      body: ListView(
        children: [
          _profileCard(context, ref),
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
          _section(AppLocalizations.of(context)?.appearance ?? 'Appearance'),
          SwitchListTile(
            title: Text(AppLocalizations.of(context)?.gridOverlay ?? 'Grid overlay (camera)'),
            value: settings.gridOverlay,
            onChanged: (v) =>
                ref.read(settingsProvider.notifier).setGridOverlay(v),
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

          if (isAdmin)
            ListTile(
              title: Text(AppLocalizations.of(context)?.mlModel ?? 'ML Model'),
              subtitle: Text(
                '${ref.watch(mlServiceProvider).modelName} v${ref.watch(mlServiceProvider).modelVersion}',
              ),
            ),
          _section('Backend Server Connection'),
          ListTile(
            leading: const Icon(Icons.dns_outlined),
            title: const Text('Server Address'),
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
                  title: const Text('Server Status'),
                  subtitle: Text(
                    health.status == 'ok'
                        ? 'Online (Connected to laptop)'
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
                    'Offline — Tap pencil icon to verify laptop IP',
                    style: TextStyle(color: Colors.red),
                  ),
                  trailing: IconButton(
                    tooltip: 'Retry',
                    icon: const Icon(Icons.refresh),
                    onPressed: () => ref.invalidate(backendHealthProvider),
                  ),
                ),
              ),
          _section(AppLocalizations.of(context)?.storage ?? 'Storage'),
          ListTile(
            title: Text(AppLocalizations.of(context)?.savedScans ?? 'Saved scans'),
            subtitle: Text('${history.totalScans} ${AppLocalizations.of(context)?.items ?? "items"}'),
          ),
          ListTile(
            title: Text(AppLocalizations.of(context)?.clearAllHistory ?? 'Clear All History'),
            textColor: Colors.red,
            onTap: () => _confirmClear(context, ref),
          ),
          if (isAdmin) ...[
            _section(AppLocalizations.of(context)?.export ?? 'Export'),
            ListTile(
              leading: const Icon(Icons.table_chart),
              title: Text(AppLocalizations.of(context)?.exportAsCsv ?? 'Export as CSV'),
              onTap: () =>
                  ref.read(shareServiceProvider).exportCsv(history.scans),
            ),
            ListTile(
              leading: const Icon(Icons.data_object),
              title: Text(AppLocalizations.of(context)?.exportAsJson ?? 'Export as JSON'),
              onTap: () =>
                  ref.read(shareServiceProvider).exportJson(history.scans),
            ),
          ],
          if (isAdmin) ...[
            _section(AppLocalizations.of(context)?.administration ?? 'Administration'),
            ListTile(
              leading: const Icon(Icons.admin_panel_settings, color: Colors.amber),
              title: Text(AppLocalizations.of(context)?.adminConsole ?? 'Admin Console'),
              subtitle: Text(AppLocalizations.of(context)?.accessDashboards ?? 'Access user & system dashboards'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => context.push('/admin-dashboard'),
            ),
          ],
          _section(AppLocalizations.of(context)?.about ?? 'About'),
          ListTile(
            title: Text(AppLocalizations.of(context)?.version ?? 'Version'),
            subtitle: const Text('v1.0.0 · NumiIT'),
          ),
          ListTile(
            title: Text(AppLocalizations.of(context)?.credits ?? 'Credits'),
            subtitle: Text(
              AppLocalizations.of(context)?.creditsDesc ?? 'Numismatic AI research — Indian coin inscriptions',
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

  Widget _profileCard(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);

    return Card(
      margin: const EdgeInsets.all(16),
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
                          auth.displayName ?? AppLocalizations.of(context)?.researcher ?? 'Researcher',
                          style: AppTypography.body(15, weight: FontWeight.bold),
                        ),
                        Text(
                          auth.email ?? '',
                          style: AppTypography.body(11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                    ),
                    onPressed: () {
                      ref.read(authProvider.notifier).logout();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Logged out successfully')),
                      );
                      context.go('/home');
                    },
                    child: Text(AppLocalizations.of(context)?.logOut ?? 'Log Out'),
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
                        backgroundColor: AppColors.accent.withValues(alpha: 0.2),
                        foregroundColor: AppColors.accent,
                        child: const Icon(Icons.person_outline, size: 24),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.of(context)?.guestResearcher ?? 'Guest Researcher',
                              style: AppTypography.body(15, weight: FontWeight.bold),
                            ),
                            Text(
                              AppLocalizations.of(context)?.logInToSync ?? 'Log in to sync search history',
                              style: AppTypography.body(11, color: AppColors.textSecondary),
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
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            elevation: 0,
                          ),
                          onPressed: () => context.push('/login', extra: '/settings'),
                          child: Text(AppLocalizations.of(context)?.signIn ?? 'Sign In', style: AppTypography.body(12, weight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.accent,
                            side: const BorderSide(color: AppColors.accent),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                          onPressed: () => context.push(
                            '/login',
                            extra: {'redirect': '/settings', 'tab': 1},
                          ),
                          child: Text(AppLocalizations.of(context)?.register ?? 'Register', style: AppTypography.body(12, weight: FontWeight.bold)),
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
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: AppTypography.body(12, color: AppColors.textSecondary,
            weight: FontWeight.w600),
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
        title: const Text('Change Backend Server IP'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter your laptop\'s local Wi-Fi IP address and port:',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: 'http://10.78.108.10:8000/api/v1',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                prefixIcon: const Icon(Icons.lan_outlined),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Example: http://10.78.108.10:8000/api/v1',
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
    );
  }
}
