import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/services/api_service.dart';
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

  String? _usersError;
  String? _scansError;
  String? _diagnosticsError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadUsers();
    _loadScans();
    _loadDiagnostics();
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
      setState(() {
        _users = users;
        _isLoadingUsers = false;
      });
    } catch (e) {
      setState(() {
        _usersError = 'Failed to load users: $e';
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
      setState(() {
        _scans = scans;
        _isLoadingScans = false;
      });
    } catch (e) {
      setState(() {
        _scansError = 'Failed to load scans: $e';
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
      setState(() {
        _diagnostics = diag;
        _isLoadingDiagnostics = false;
      });
    } catch (e) {
      setState(() {
        _diagnosticsError = 'Failed to load diagnostics: $e';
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
        SnackBar(content: Text('Failed to update role: $e')),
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
          SnackBar(content: Text('Failed to delete user: $e')),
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
          SnackBar(content: Text('Failed to delete scan: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = MediaQuery.sizeOf(context).width > 800;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. In-Page Top Navigation & Banner (Always provides explicit Back navigation)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.arrow_back, size: 16),
                      label: const Text('Back to Settings'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark ? Colors.white : AppColors.textPrimary,
                        side: BorderSide(
                          color: isDark ? Colors.white24 : Colors.black12,
                        ),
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
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.amber, width: 1),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.admin_panel_settings, color: Colors.amber, size: 14),
                          SizedBox(width: 4),
                          Text(
                            'Administrator Portal',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.amber,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.shield_outlined, color: Colors.amber, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Admin Console',
                            style: AppTypography.display(20, weight: FontWeight.bold),
                          ),
                          Text(
                            'User governance, scan verification, and live diagnostics.',
                            style: AppTypography.body(12, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 2. Styled TabBar
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.primaryMid.withValues(alpha: 0.6)
                  : Colors.grey.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: TabBar(
              controller: _tabController,
              indicatorColor: AppColors.accent,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.accent, width: 1.5),
              ),
              labelColor: AppColors.accent,
              unselectedLabelColor: isDark ? Colors.white70 : Colors.black54,
              labelStyle: AppTypography.body(13, weight: FontWeight.bold),
              tabs: [
                Tab(
                  icon: const Icon(Icons.people_outline, size: 18),
                  text: 'Users (${_users.length})',
                ),
                Tab(
                  icon: const Icon(Icons.history_edu_outlined, size: 18),
                  text: 'Global Scans (${_scans.length})',
                ),
                const Tab(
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

  Widget _buildUsersTab(bool isDark) {
    if (_isLoadingUsers) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_usersError != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_usersError!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadUsers,
              child: const Text('Retry'),
            )
          ],
        ),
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

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
              ),
            ),
            color: isDark ? AppColors.primaryMid.withValues(alpha: 0.4) : Colors.white,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: CircleAvatar(
                backgroundColor: userRole == 'admin'
                    ? Colors.amber.withValues(alpha: 0.2)
                    : AppColors.accent.withValues(alpha: 0.2),
                foregroundColor: userRole == 'admin' ? Colors.amber : AppColors.accent,
                child: Text(userName.isNotEmpty ? userName[0].toUpperCase() : 'U'),
              ),
              title: Row(
                children: [
                  Flexible(
                    child: Text(userName, style: AppTypography.body(15, weight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(width: 8),
                  if (ssoProvider == 'google')
                    const Tooltip(
                      message: 'Connected with Google SSO',
                      child: Icon(Icons.g_mobiledata, color: Colors.blue, size: 24),
                    ),
                ],
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  if (userMobile != null && userMobile.isNotEmpty)
                    Text('Mobile: $userMobile', style: AppTypography.body(12, color: AppColors.textSecondary)),
                  Text('Email: $userEmail', style: AppTypography.body(12, color: AppColors.textSecondary)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: userRole == 'admin'
                          ? Colors.amber.withValues(alpha: 0.15)
                          : Colors.grey.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      userRole.toUpperCase(),
                      style: AppTypography.body(10,
                          color: userRole == 'admin' ? Colors.amber : AppColors.textSecondary,
                          weight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButton<String>(
                    value: userRole,
                    underline: const SizedBox(),
                    icon: const Icon(Icons.arrow_drop_down),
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
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                    onPressed: () => _deleteUser(userId, userEmail),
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
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_scansError!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadScans,
              child: const Text('Retry'),
            )
          ],
        ),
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
          final primaryScript = scan['primary_script'] as String? ?? 'Unknown';
          final confidence = (scan['primary_confidence'] as num? ?? 0.0) * 100;
          final scannedAtStr = scan['scanned_at'] as String? ?? '';
          final thumbnail = scan['thumbnail_path'] as String? ?? '';

          DateTime? scannedAt;
          try {
            scannedAt = DateTime.parse(scannedAtStr);
          } catch (_) {}

          final timeText = scannedAt != null
              ? '${scannedAt.day}/${scannedAt.month}/${scannedAt.year} ${scannedAt.hour}:${scannedAt.minute.toString().padLeft(2, '0')}'
              : scannedAtStr;

          final settings = ref.read(apiServiceProvider);
          final backendUrl = settings.baseUrl.replaceAll('/api/v1', '');
          final thumbnailUrl = thumbnail.startsWith('http') ? thumbnail : '$backendUrl/$thumbnail';

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
              ),
            ),
            color: isDark ? AppColors.primaryMid.withValues(alpha: 0.4) : Colors.white,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  thumbnailUrl,
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 48,
                    height: 48,
                    color: Colors.white10,
                    child: const Icon(Icons.image_not_supported_outlined, size: 20),
                  ),
                ),
              ),
              title: Text(
                'Script: $primaryScript (${confidence.round()}%)',
                style: AppTypography.body(14, weight: FontWeight.bold),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Text('Owner: $userEmail', style: AppTypography.body(12, color: AppColors.textSecondary)),
                  const SizedBox(height: 4),
                  Text(timeText, style: AppTypography.body(11, color: Colors.grey)),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_forward_ios, size: 16),
                    onPressed: () {
                      context.push('/result/$scanId');
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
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
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_diagnosticsError!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadDiagnostics,
              child: const Text('Retry'),
            )
          ],
        ),
      );
    }
    if (_diagnostics == null) {
      return const Center(child: Text('No diagnostic data available.'));
    }

    final diag = _diagnostics!;
    final storage = diag['storage'] as Map<String, dynamic>? ?? {};
    final models = diag['model_service'] as Map<String, dynamic>? ?? {};
    final initialAdmins = (diag['initial_admins_provisioned'] as List<dynamic>? ?? []).join(', ');

    return RefreshIndicator(
      onRefresh: _loadDiagnostics,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // System Health Card
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.dns, color: Colors.green),
                      const SizedBox(width: 8),
                      Text('System Health: ${diag['status']?.toString().toUpperCase()}',
                          style: AppTypography.body(15, weight: FontWeight.bold, color: Colors.green)),
                      const Spacer(),
                      Text('v${diag['version'] ?? "1.0.0"}', style: AppTypography.body(12, color: AppColors.textSecondary)),
                    ],
                  ),
                  const Divider(height: 24),
                  _diagRow('Total Registered Users', '${diag['total_users'] ?? 0}'),
                  _diagRow('Total Scans in Database', '${diag['total_scans'] ?? 0}'),
                  _diagRow('Initial Admins Provisioned', initialAdmins),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Storage Isolation Card
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.folder_shared_outlined, color: AppColors.accent),
                      const SizedBox(width: 8),
                      Text('Storage Isolation & Hygiene', style: AppTypography.body(15, weight: FontWeight.bold)),
                    ],
                  ),
                  const Divider(height: 24),
                  _diagRow('User-Isolated Folders', '${storage['user_isolated_folders_count'] ?? 0} directories'),
                  _diagRow('Isolated Scans Data Size', '${((storage['user_isolated_size_bytes'] ?? 0) / 1024).round()} KB'),
                  _diagRow('Legacy Quarantined Files', '${storage['legacy_quarantine_files_count'] ?? 0} files'),
                  _diagRow('Quarantine Data Size', '${((storage['legacy_quarantine_size_bytes'] ?? 0) / 1024).round()} KB'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // ML Pipelines Status
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.memory, color: Colors.amber),
                      const SizedBox(width: 8),
                      Text('Machine Learning Pipelines', style: AppTypography.body(15, weight: FontWeight.bold)),
                    ],
                  ),
                  const Divider(height: 24),
                  _diagRow('Coin Detector Model', '${models['coin_detector'] ?? "Operational"}'),
                  _diagRow('Character Recognizer', '${models['character_recognizer'] ?? "Operational"}'),
                  _diagRow('Coin Classifier Model', '${models['classifier'] ?? "Operational"}'),
                  _diagRow('Inference Engine State', models['models_loaded'] == true ? 'Loaded in Memory' : 'Ready / On-Demand'),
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

  Widget _diagRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTypography.body(13, color: AppColors.textSecondary)),
          Flexible(
            child: Text(value, style: AppTypography.body(13, weight: FontWeight.bold), textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }
}
