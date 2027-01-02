import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/services/api_service.dart';
import '../../core/utils/error_formatter.dart';
import '../../shared/utils/scan_image.dart';
import '../../shared/widgets/error_state_card.dart';
import '../../shared/widgets/web_footer.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<dynamic> _users = [];
  List<dynamic> _scans = [];
  Map<String, dynamic>? _diagnostics;

  bool _isLoadingUsers = true;
  bool _isLoadingScans = true;
  bool _isLoadingDiagnostics = true;

  FormattedError? _usersError;
  FormattedError? _scansError;
  FormattedError? _diagnosticsError;

  double _coinThreshold = 0.40;
  double _pairedThreshold = 0.40;
  bool _isSavingThresholds = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadUsers();
    _loadScans();
    _loadDiagnostics();
    _loadThresholds();
  }

  Future<void> _loadThresholds() async {
    try {
      final t = await ref.read(apiServiceProvider).getThresholds();
      if (!mounted) return;
      setState(() {
        _coinThreshold = t['coin_threshold'] ?? 0.40;
        _pairedThreshold = t['paired_threshold'] ?? 0.40;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppErrorFormatter.snackBarMessage(e, isAdmin: true, action: 'load thresholds'),
          ),
        ),
      );
    }
  }

  Future<void> _saveThresholds() async {
    setState(() => _isSavingThresholds = true);
    try {
      final updated = await ref.read(apiServiceProvider).updateThresholds(
        coinThreshold: _coinThreshold,
        pairedThreshold: _pairedThreshold,
      );
      if (!mounted) return;
      setState(() {
        _coinThreshold = updated['coin_threshold'] ?? _coinThreshold;
        _pairedThreshold = updated['paired_threshold'] ?? _pairedThreshold;
        _isSavingThresholds = false;
      });
      ref.invalidate(thresholdsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saved: Coin ${(_coinThreshold * 100).round()}%, Two-Sided ${(_pairedThreshold * 100).round()}%',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingThresholds = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppErrorFormatter.snackBarMessage(e, isAdmin: true, action: 'save thresholds'),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    setState(() {
      _isLoadingUsers = true;
      _usersError = null;
    });
    try {
      final users = await ref.read(apiServiceProvider).getAllUsers();
      if (!mounted) return;
      setState(() {
        _users = users;
        _isLoadingUsers = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _usersError = AppErrorFormatter.format(e, isAdmin: true, action: 'load users');
        _isLoadingUsers = false;
      });
    }
  }

  Future<void> _loadScans() async {
    setState(() {
      _isLoadingScans = true;
      _scansError = null;
    });
    try {
      final scans = await ref.read(apiServiceProvider).getAllScansAdmin();
      if (!mounted) return;
      setState(() {
        _scans = scans;
        _isLoadingScans = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _scansError = AppErrorFormatter.format(e, isAdmin: true, action: 'load scans');
        _isLoadingScans = false;
      });
    }
  }

  Future<void> _loadDiagnostics() async {
    setState(() {
      _isLoadingDiagnostics = true;
      _diagnosticsError = null;
    });
    try {
      final diag = await ref.read(apiServiceProvider).getAdminDiagnostics();
      if (!mounted) return;
      setState(() {
        _diagnostics = diag;
        _isLoadingDiagnostics = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _diagnosticsError = AppErrorFormatter.format(e, isAdmin: true, action: 'load diagnostics');
        _isLoadingDiagnostics = false;
      });
    }
  }

  Future<void> _changeRole(int userId, String newRole) async {
    try {
      await ref.read(apiServiceProvider).updateUserRole(userId, newRole);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Successfully updated user role to $newRole')),
      );
      _loadUsers();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppErrorFormatter.snackBarMessage(e, isAdmin: true, action: 'update role'),
          ),
        ),
      );
    }
  }

  Future<void> _deleteUser(int userId, String userEmail) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete User?'),
        content: Text('Are you sure you want to delete user "$userEmail"? This action is permanent.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await ref.read(apiServiceProvider).deleteUser(userId);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User deleted successfully')),
        );
        _loadUsers();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppErrorFormatter.snackBarMessage(e, isAdmin: true, action: 'delete user'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _deleteScan(int scanId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Scan globally?'),
        content: const Text('Are you sure you want to delete this scan from database?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await ref.read(apiServiceProvider).deleteScan(scanId);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Scan deleted successfully')),
        );
        _loadScans();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppErrorFormatter.snackBarMessage(e, isAdmin: true, action: 'delete scan'),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = MediaQuery.sizeOf(context).width > 800;
    final bgColor = isDark ? AppColors.primaryDark : AppColors.surface;
    final cardColor = isDark ? AppColors.primaryMid : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);
    final mutedText = isDark ? Colors.white60 : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: bgColor,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. In-Page Top Banner (Back button shown on wide web layouts only; mobile uses AppHeader)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isWide) ...[
                    Row(
                      children: [
                        OutlinedButton.icon(
                          icon: const Icon(Icons.arrow_back, size: 16),
                          label: const Text('Back to Settings'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: isDark ? Colors.white : AppColors.textPrimary,
                            side: BorderSide(color: borderColor),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/settings');
                            }
                          },
                        ),
                        const Spacer(),
                        _adminPortalPill(),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.shield_outlined, color: Colors.amber, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Admin Console',
                                  style: AppTypography.display(
                                    18,
                                    color: isDark ? Colors.white : AppColors.textPrimary,
                                    weight: FontWeight.bold,
                                  ),
                                ),
                                if (!isWide) _adminPortalPill(),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'User governance, scan verification, and live diagnostics.',
                              style: AppTypography.body(12, color: mutedText),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.amber.withValues(alpha: 0.12)
                          : Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark
                            ? Colors.amber.withValues(alpha: 0.35)
                            : Colors.amber.shade300,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: isDark ? Colors.amber.shade300 : Colors.amber.shade800,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Model scope: Single-side coin scanning works properly only on Rudrasena coins. Two-sided scanning covers other Western Kshatrapa rulers, but many still lack enough sample coins and may produce errors or unconfirmed results.',
                            style: AppTypography.body(
                              11,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ).copyWith(height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 2. Styled TabBar
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: TabBar(
              controller: _tabController,
              dividerColor: Colors.transparent,
              labelPadding: EdgeInsets.zero,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.accent, width: 1.2),
              ),
              labelColor: AppColors.accent,
              unselectedLabelColor: isDark ? Colors.white60 : Colors.black54,
              labelStyle: AppTypography.body(12, weight: FontWeight.bold),
              unselectedLabelStyle: AppTypography.body(12, weight: FontWeight.w500),
              tabs: [
                Tab(
                  height: 48,
                  iconMargin: const EdgeInsets.only(bottom: 2),
                  icon: const Icon(Icons.people_outline, size: 18),
                  text: 'Users (${_users.length})',
                ),
                Tab(
                  height: 48,
                  iconMargin: const EdgeInsets.only(bottom: 2),
                  icon: const Icon(Icons.history_edu_outlined, size: 18),
                  text: 'Scans (${_scans.length})',
                ),
                const Tab(
                  height: 48,
                  iconMargin: EdgeInsets.only(bottom: 2),
                  icon: Icon(Icons.monitor_heart_outlined, size: 18),
                  text: 'Diagnostics',
                ),
              ],
            ),
          ),

          // 3. TabBar Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildUsersTab(isDark),
                _buildScansTab(isDark),
                _buildDiagnosticsTab(isDark, isWide),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _adminPortalPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.8), width: 1),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.admin_panel_settings, color: Colors.amber, size: 13),
          SizedBox(width: 4),
          Text(
            'Admin Portal',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.amber,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUsersTab(bool isDark) {
    if (_isLoadingUsers) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_usersError != null) {
      return ErrorStateCard(
        error: _usersError!,
        onRetry: _loadUsers,
        showCodeBadge: true,
      );
    }
    if (_users.isEmpty) {
      return const Center(child: Text('No users registered.'));
    }

    return RefreshIndicator(
      onRefresh: _loadUsers,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _users.length,
        itemBuilder: (context, index) {
          final user = _users[index];
          final userId = user['id'] as int;
          final userName = user['name'] as String? ?? 'No Name';
          final userEmail = user['email'] as String? ?? '';
          final userMobile = user['mobile_number'] as String?;
          final userRole = user['role'] as String? ?? 'user';
          final ssoProvider = user['sso_provider'] as String?;

          final isAdminRole = userRole == 'admin';
          final cardColor = isDark ? AppColors.primaryMid : Colors.white;
          final borderColor = isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.08);
          final titleColor = isDark ? Colors.white : AppColors.textPrimary;
          final mutedColor = isDark ? Colors.white70 : AppColors.textSecondary;

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            elevation: 0,
            color: cardColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: borderColor),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: isAdminRole
                            ? Colors.amber.withValues(alpha: 0.2)
                            : AppColors.accent.withValues(alpha: 0.2),
                        foregroundColor: isAdminRole ? Colors.amber : AppColors.accent,
                        child: Text(
                          userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    userName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.body(15, color: titleColor, weight: FontWeight.bold),
                                  ),
                                ),
                                if (ssoProvider == 'google') ...[
                                  const SizedBox(width: 4),
                                  const Tooltip(
                                    message: 'Connected with Google SSO',
                                    child: Icon(Icons.g_mobiledata, color: Colors.blue, size: 22),
                                  ),
                                ],
                              ],
                            ),
                            if (userEmail.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                userEmail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.body(12, color: mutedColor),
                              ),
                            ],
                            if (userMobile != null && userMobile.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                userMobile,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.body(12, color: mutedColor),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Divider(height: 1, color: borderColor),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isAdminRole
                              ? Colors.amber.withValues(alpha: 0.16)
                              : (isDark ? Colors.white10 : Colors.grey.withValues(alpha: 0.12)),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          userRole.toUpperCase(),
                          style: AppTypography.body(
                            10,
                            color: isAdminRole ? Colors.amber : mutedColor,
                            weight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Spacer(),
                      DropdownButton<String>(
                        value: userRole,
                        dropdownColor: cardColor,
                        underline: const SizedBox(),
                        style: AppTypography.body(13, color: titleColor, weight: FontWeight.w600),
                        icon: Icon(Icons.arrow_drop_down, color: mutedColor),
                        onChanged: (newRole) {
                          if (newRole != null && newRole != userRole) {
                            _changeRole(userId, newRole);
                          }
                        },
                        items: const [
                          DropdownMenuItem(value: 'user', child: Text('User')),
                          DropdownMenuItem(value: 'admin', child: Text('Admin')),
                        ],
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Delete user',
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                        onPressed: () => _deleteUser(userId, userEmail),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildScansTab(bool isDark) {
    if (_isLoadingScans) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_scansError != null) {
      return ErrorStateCard(
        error: _scansError!,
        onRetry: _loadScans,
        showCodeBadge: true,
      );
    }
    if (_scans.isEmpty) {
      return const Center(child: Text('No scans recorded in database.'));
    }

    return RefreshIndicator(
      onRefresh: _loadScans,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _scans.length,
        itemBuilder: (context, index) {
          final scan = _scans[index];
          final scanId = scan['id'] as int;
          final userEmail = scan['user_email'] as String? ?? 'guest';
          final scanMode = scan['scan_mode'] as String? ?? 'coin';
          final primaryScript = scan['primary_script'] as String? ?? 'Unknown';
          final confidence = (scan['primary_confidence'] as num? ?? 0.0) * 100;
          final scannedAtStr = scan['scanned_at'] as String? ?? '';
          final thumbnail = scan['thumbnail_path'] as String? ?? '';

          DateTime? scannedAt;
          try {
            scannedAt = DateTime.parse(scannedAtStr);
          } catch (_) {}

          final timeText = scannedAt != null
              ? '${scannedAt.toLocal().day}/${scannedAt.toLocal().month}/${scannedAt.toLocal().year} ${scannedAt.toLocal().hour.toString().padLeft(2, '0')}:${scannedAt.toLocal().minute.toString().padLeft(2, '0')}'
              : scannedAtStr;

          final settings = ref.read(apiServiceProvider);
          final backendUrl = settings.baseUrl.replaceAll('/api/v1', '');
          final cleanThumb = thumbnail.startsWith('/') ? thumbnail.substring(1) : thumbnail;
          final thumbnailUrl = thumbnail.startsWith('http') ? thumbnail : '$backendUrl/$cleanThumb';

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.08),
              ),
            ),
            color: isDark ? AppColors.primaryMid : Colors.white,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              leading: ScanImage(
                path: thumbnailUrl,
                width: 48,
                height: 48,
                fit: BoxFit.cover,
                borderRadius: BorderRadius.circular(8),
              ),
              title: Text(
                'Script: $primaryScript (${confidence.round()}%)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body(
                  14,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                  weight: FontWeight.bold,
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 3),
                  Text(
                    'Owner: $userEmail',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(
                      12,
                      color: isDark ? Colors.white70 : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    timeText,
                    style: AppTypography.body(
                      11,
                      color: isDark ? Colors.white54 : Colors.grey,
                    ),
                  ),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.arrow_forward_ios,
                      size: 16,
                      color: isDark ? Colors.white60 : AppColors.textSecondary,
                    ),
                    onPressed: () {
                      if (scanMode == 'paired' || scanMode == 'paired_classification') {
                        context.push('/paired-result/$scanId');
                      } else {
                        context.push('/result/$scanId');
                      }
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                    onPressed: () => _deleteScan(scanId),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDiagnosticsTab(bool isDark, bool isWide) {
    if (_isLoadingDiagnostics) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_diagnosticsError != null) {
      return ErrorStateCard(
        error: _diagnosticsError!,
        onRetry: _loadDiagnostics,
        showCodeBadge: true,
      );
    }
    if (_diagnostics == null) {
      return const Center(child: Text('No diagnostic data available.'));
    }

    final diag = _diagnostics!;
    final storage = diag['storage'] as Map<String, dynamic>? ?? {};
    final models = diag['model_service'] as Map<String, dynamic>? ?? {};
    final initialAdmins = (diag['initial_admins_provisioned'] as List<dynamic>? ?? []).join(', ');

    final cardColor = isDark ? AppColors.primaryMid : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: borderColor),
    );
    final titleColor = isDark ? Colors.white : AppColors.textPrimary;

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([_loadDiagnostics(), _loadThresholds()]);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Confidence Threshold Controls (Persisted in Backend DB)
          Card(
            elevation: 0,
            color: cardColor,
            shape: cardShape,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.tune, color: AppColors.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Recognition Confidence Thresholds',
                          style: AppTypography.body(15, color: titleColor, weight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Adjust minimum confidence required to confirm a ruler. Changes save directly to the backend database.',
                    style: AppTypography.body(12, color: isDark ? Colors.white60 : AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Coin Recognition (1-Sided)',
                          style: AppTypography.body(13, color: titleColor, weight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        '${(_coinThreshold * 100).round()}%',
                        style: AppTypography.body(14, color: AppColors.accent, weight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Slider(
                    value: _coinThreshold.clamp(0.05, 0.95),
                    min: 0.05,
                    max: 0.95,
                    divisions: 18,
                    activeColor: AppColors.accent,
                    label: '${(_coinThreshold * 100).round()}%',
                    onChanged: (v) => setState(() => _coinThreshold = v),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Two-Sided Attribution',
                          style: AppTypography.body(13, color: titleColor, weight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        '${(_pairedThreshold * 100).round()}%',
                        style: AppTypography.body(14, color: AppColors.accent, weight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Slider(
                    value: _pairedThreshold.clamp(0.05, 0.95),
                    min: 0.05,
                    max: 0.95,
                    divisions: 18,
                    activeColor: AppColors.accent,
                    label: '${(_pairedThreshold * 100).round()}%',
                    onChanged: (v) => setState(() => _pairedThreshold = v),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: AppColors.primaryDark,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: _isSavingThresholds
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryDark),
                            )
                          : const Icon(Icons.save_outlined),
                      label: Text(
                        _isSavingThresholds ? 'Saving...' : 'Save Thresholds to Backend',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onPressed: _isSavingThresholds ? null : _saveThresholds,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // System Health Card
          Card(
            elevation: 0,
            color: cardColor,
            shape: cardShape,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.dns, color: Colors.green),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'System Health: ${diag['status']?.toString().toUpperCase()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.body(15, weight: FontWeight.bold, color: Colors.green),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'v${diag['version'] ?? "1.0.0"}',
                        style: AppTypography.body(12, color: isDark ? Colors.white60 : AppColors.textSecondary),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  _diagRow('Total Registered Users', '${diag['total_users'] ?? 0}', isDark),
                  _diagRow('Total Scans in Database', '${diag['total_scans'] ?? 0}', isDark),
                  _diagRow('Initial Admins Provisioned', initialAdmins, isDark),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Storage Isolation Card
          Card(
            elevation: 0,
            color: cardColor,
            shape: cardShape,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.folder_shared_outlined, color: AppColors.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Storage Isolation & Hygiene',
                          style: AppTypography.body(15, color: titleColor, weight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  _diagRow('User-Isolated Folders', '${storage['user_isolated_folders_count'] ?? 0} directories', isDark),
                  _diagRow('Isolated Scans Data Size', '${((storage['user_isolated_size_bytes'] ?? 0) / 1024).round()} KB', isDark),
                  _diagRow('Legacy Quarantined Files', '${storage['legacy_quarantine_files_count'] ?? 0} files', isDark),
                  _diagRow('Quarantine Data Size', '${((storage['legacy_quarantine_size_bytes'] ?? 0) / 1024).round()} KB', isDark),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // ML Pipelines Status
          Card(
            elevation: 0,
            color: cardColor,
            shape: cardShape,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.memory, color: Colors.amber),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Machine Learning Pipelines',
                          style: AppTypography.body(15, color: titleColor, weight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  _diagRow('Coin Detector Model', '${models['coin_detector'] ?? "Operational"}', isDark),
                  _diagRow('Character Recognizer', '${models['character_recognizer'] ?? "Operational"}', isDark),
                  _diagRow('Coin Classifier Model', '${models['classifier'] ?? "Operational"}', isDark),
                  _diagRow('Inference Engine State', models['models_loaded'] == true ? 'Loaded in Memory' : 'Ready / On-Demand', isDark),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          Center(
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.primaryDark,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh Diagnostics', style: TextStyle(fontWeight: FontWeight.bold)),
              onPressed: _loadDiagnostics,
            ),
          ),
          if (isWide) ...[
            const SizedBox(height: 32),
            const WebFooter(),
          ],
        ],
      ),
    );
  }

  Widget _diagRow(String label, String value, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: Text(
              label,
              style: AppTypography.body(
                13,
                color: isDark ? Colors.white60 : AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              style: AppTypography.body(
                13,
                color: isDark ? Colors.white : AppColors.textPrimary,
                weight: FontWeight.bold,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}
