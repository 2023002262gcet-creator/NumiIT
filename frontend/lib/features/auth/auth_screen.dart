import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/providers/auth_provider.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.redirectTo, this.initialTab = 0});

  final String? redirectTo;
  final int initialTab;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Form Keys
  final _loginFormKey = GlobalKey<FormState>();
  final _registerFormKey = GlobalKey<FormState>();

  // Login Form Controllers
  final _loginIdentifierController = TextEditingController();
  final _loginPasswordController = TextEditingController();

  // Registration Form Controllers
  final _registerNameController = TextEditingController();
  final _registerMobileController = TextEditingController();
  final _registerEmailController = TextEditingController();
  final _registerPasswordController = TextEditingController();
  final _registerConfirmPasswordController = TextEditingController();

  // Password Visibility
  bool _obscureLoginPassword = true;
  bool _obscureRegisterPassword = true;
  bool _obscureRegisterConfirmPassword = true;

  // Loading & State
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );

    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() {
          _errorMessage = null;
        });
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loginIdentifierController.dispose();
    _loginPasswordController.dispose();
    _registerNameController.dispose();
    _registerMobileController.dispose();
    _registerEmailController.dispose();
    _registerPasswordController.dispose();
    _registerConfirmPasswordController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    setState(() {
      _errorMessage = message;
    });
  }

  String _normalizeMobile(String input) {
    final trimmed = input.trim().replaceAll(RegExp(r'[\s\-]'), '');
    if (trimmed.startsWith('+')) {
      return trimmed;
    }
    if (trimmed.startsWith('0') && trimmed.length == 11) {
      return '+91${trimmed.substring(1)}';
    }
    if (RegExp(r'^[0-9]{10}$').hasMatch(trimmed)) {
      return '+91$trimmed';
    }
    return trimmed;
  }

  void _navigateAfterAuth() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (widget.redirectTo != null && widget.redirectTo!.isNotEmpty) {
      context.go(widget.redirectTo!);
    } else {
      context.go('/home');
    }
  }

  // ---------------------------------------------------------------------------
  // Action Handlers
  // ---------------------------------------------------------------------------

  Future<void> _handleLogin() async {
    if (!_loginFormKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final identifier = _loginIdentifierController.text.trim();
    final password = _loginPasswordController.text;

    bool success = false;
    if (identifier.contains('@')) {
      success = await ref.read(authProvider.notifier).login(identifier, password);
    } else {
      final normalizedMobile = _normalizeMobile(identifier);
      success = await ref.read(authProvider.notifier).loginWithMobile(normalizedMobile, password);
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (success) {
      final user = ref.read(authProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Welcome back, ${user.displayName ?? "Researcher"}!'),
          backgroundColor: AppColors.successGreen,
        ),
      );
      _navigateAfterAuth();
    } else {
      final authError = ref.read(authProvider).error;
      _showError(authError ?? 'Invalid credentials or account does not exist.');
    }
  }

  Future<void> _handleRegister() async {
    if (!_registerFormKey.currentState!.validate()) return;

    final name = _registerNameController.text.trim();
    final email = _registerEmailController.text.trim();
    final password = _registerPasswordController.text;
    final rawMobile = _registerMobileController.text.trim();
    final normalizedMobile = rawMobile.isNotEmpty ? _normalizeMobile(rawMobile) : null;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final registered = await ref.read(authProvider.notifier).register(
          name,
          email,
          password,
          mobileNumber: normalizedMobile,
        );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (registered) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Account created successfully! Welcome, $name.'),
          backgroundColor: AppColors.successGreen,
        ),
      );
      _navigateAfterAuth();
    } else {
      final authError = ref.read(authProvider).error;
      _showError(authError ?? 'Registration failed. Please try again.');
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final success = await ref.read(authProvider.notifier).loginWithGoogle();
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Successfully signed in with Google'),
          backgroundColor: AppColors.successGreen,
        ),
      );
      _navigateAfterAuth();
    } else {
      _showError('Google Sign-In failed or was cancelled.');
    }
  }

  void _showForgotPasswordDialog(BuildContext context, bool isDark) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.primaryMid : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.help_outline, color: AppColors.accent),
            const SizedBox(width: 8),
            Text(
              'Account Recovery',
              style: AppTypography.display(16, color: isDark ? Colors.white : AppColors.textPrimary),
            ),
          ],
        ),
        content: Text(
          'For institutional security, password recovery is managed by your system administrator. Please contact your administrator to reset your password.',
          style: AppTypography.body(13, color: isDark ? Colors.white70 : AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK', style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Build Methods
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: isDark ? AppColors.primaryDark : AppColors.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: isDark ? Colors.white : AppColors.textPrimary),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            16,
            24,
            16 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 440),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? AppColors.primaryMid.withValues(alpha: 0.85) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                )
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Seal / Icon
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.account_balance,
                      color: AppColors.accent,
                      size: 38,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    'NumiIT Portal',
                    style: AppTypography.display(24, color: isDark ? Colors.white : AppColors.textPrimary),
                  ),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    'Ancient Coin Analysis & Epigraphy Platform',
                    style: AppTypography.body(12, color: AppColors.textSecondary),
                  ),
                ),
                const SizedBox(height: 24),

                // Error Notification Box
                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: AppTypography.body(12, color: Colors.redAccent),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Form Content
                TabBar(
                  controller: _tabController,
                  indicatorColor: AppColors.accent,
                  labelColor: AppColors.accent,
                  unselectedLabelColor: isDark ? Colors.white54 : AppColors.textSecondary,
                  indicatorWeight: 3,
                  labelPadding: EdgeInsets.zero,
                  tabs: const [
                    Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text('Sign In'))),
                    Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text('Create Account'))),
                  ],
                ),
                const SizedBox(height: 24),
                AnimatedSize(
                  duration: const Duration(milliseconds: 250),
                  child: [
                    _buildSignInForm(),
                    _buildRegistrationForm(),
                  ][_tabController.index],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(child: Divider(color: isDark ? Colors.white12 : Colors.black12)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text('OR', style: AppTypography.body(11, color: AppColors.textSecondary)),
                    ),
                    Expanded(child: Divider(color: isDark ? Colors.white12 : Colors.black12)),
                  ],
                ),
                const SizedBox(height: 16),

                // SSO Button
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(
                      color: isDark ? Colors.white24 : Colors.black12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: Container(
                    height: 20,
                    width: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFF4285F4).withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: const Text(
                      'G',
                      style: TextStyle(
                        color: Color(0xFF4285F4),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  label: Text(
                    'Continue with Google',
                    style: AppTypography.body(14, color: isDark ? Colors.white : AppColors.textPrimary, weight: FontWeight.w600),
                  ),
                  onPressed: _isLoading ? null : _handleGoogleSignIn,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 1: Unified Sign In Form
  // ---------------------------------------------------------------------------

  Widget _buildSignInForm() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Form(
      key: _loginFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _loginIdentifierController,
            keyboardType: TextInputType.emailAddress,
            style: TextStyle(color: isDark ? Colors.white : AppColors.textPrimary),
            decoration: _inputDecoration(
              'Mobile Number or Email',
              Icons.perm_identity_outlined,
            ).copyWith(
              hintText: '+91 98765 43210 or name@example.com',
              hintStyle: TextStyle(
                color: isDark ? Colors.white24 : Colors.black26,
                fontSize: 12,
              ),
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) {
                return 'Please enter your mobile number or email';
              }
              final trimmed = val.trim();
              if (trimmed.contains('@')) {
                if (!trimmed.contains('.') || trimmed.length < 5) {
                  return 'Please enter a valid email address';
                }
              } else {
                final digits = trimmed.replaceAll(RegExp(r'\D'), '');
                if (digits.length < 10) {
                  return 'Enter a valid 10-digit mobile number';
                }
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _loginPasswordController,
            obscureText: _obscureLoginPassword,
            style: TextStyle(color: isDark ? Colors.white : AppColors.textPrimary),
            decoration: _inputDecoration('Password', Icons.lock_outline).copyWith(
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureLoginPassword ? Icons.visibility_off : Icons.visibility,
                  color: AppColors.textSecondary,
                ),
                onPressed: () => setState(() => _obscureLoginPassword = !_obscureLoginPassword),
              ),
            ),
            validator: (val) {
              if (val == null || val.isEmpty) return 'Password is required';
              if (val.length < 6) return 'Password must be at least 6 characters';
              return null;
            },
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => _showForgotPasswordDialog(context, isDark),
              child: const Text('Forgot Password?', style: TextStyle(color: AppColors.accent, fontSize: 13)),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: AppColors.primaryDark,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            onPressed: _isLoading ? null : _handleLogin,
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryDark),
                  )
                : Text('Sign In', style: AppTypography.body(15, weight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 2: Single-Step Registration Form
  // ---------------------------------------------------------------------------

  Widget _buildRegistrationForm() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Form(
      key: _registerFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _registerNameController,
            textCapitalization: TextCapitalization.words,
            style: TextStyle(color: isDark ? Colors.white : AppColors.textPrimary),
            decoration: _inputDecoration('Full Name', Icons.badge_outlined),
            validator: (val) => (val == null || val.trim().isEmpty) ? 'Full Name is required' : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _registerMobileController,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[\d\+\-\s]')),
            ],
            style: TextStyle(color: isDark ? Colors.white : AppColors.textPrimary),
            decoration: _inputDecoration('Mobile Number (Optional)', Icons.phone_android_outlined).copyWith(
              hintText: '+91 98765 43210',
              hintStyle: TextStyle(
                color: isDark ? Colors.white24 : Colors.black26,
                fontSize: 12,
              ),
              helperText: 'Indian (10 digits) or International (+E.164)',
              helperStyle: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            validator: (val) {
              if (val != null && val.trim().isNotEmpty) {
                final digits = val.replaceAll(RegExp(r'\D'), '');
                if (digits.length < 10) return 'Must be at least 10 digits';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _registerEmailController,
            keyboardType: TextInputType.emailAddress,
            style: TextStyle(color: isDark ? Colors.white : AppColors.textPrimary),
            decoration: _inputDecoration('Email Address', Icons.email_outlined).copyWith(
              hintText: 'user@example.com',
              hintStyle: TextStyle(
                color: isDark ? Colors.white24 : Colors.black26,
                fontSize: 12,
              ),
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) return 'Email is required';
              if (!val.contains('@') || !val.contains('.')) {
                return 'Enter a valid email address';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _registerPasswordController,
            obscureText: _obscureRegisterPassword,
            style: TextStyle(color: isDark ? Colors.white : AppColors.textPrimary),
            decoration: _inputDecoration('Password (min 8 chars)', Icons.lock_outline).copyWith(
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureRegisterPassword ? Icons.visibility_off : Icons.visibility,
                  color: AppColors.textSecondary,
                ),
                onPressed: () => setState(() => _obscureRegisterPassword = !_obscureRegisterPassword),
              ),
            ),
            validator: (val) {
              if (val == null || val.isEmpty) return 'Password is required';
              if (val.length < 8) return 'Password must be at least 8 characters';
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _registerConfirmPasswordController,
            obscureText: _obscureRegisterConfirmPassword,
            style: TextStyle(color: isDark ? Colors.white : AppColors.textPrimary),
            decoration: _inputDecoration('Confirm Password', Icons.lock_outline).copyWith(
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureRegisterConfirmPassword ? Icons.visibility_off : Icons.visibility,
                  color: AppColors.textSecondary,
                ),
                onPressed: () => setState(() => _obscureRegisterConfirmPassword = !_obscureRegisterConfirmPassword),
              ),
            ),
            validator: (val) {
              if (val == null || val.isEmpty) return 'Please confirm your password';
              if (val != _registerPasswordController.text) return 'Passwords do not match';
              return null;
            },
          ),
          const SizedBox(height: 22),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: AppColors.primaryDark,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            onPressed: _isLoading ? null : _handleRegister,
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryDark),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.person_add_outlined, size: 18),
                      const SizedBox(width: 8),
                      Text('Create Account', style: AppTypography.body(15, weight: FontWeight.bold)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Input Decoration Styler
  // ---------------------------------------------------------------------------

  InputDecoration _inputDecoration(String label, IconData prefixIcon) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
      prefixIcon: Icon(prefixIcon, color: AppColors.accent, size: 20),
      filled: true,
      fillColor: isDark ? Colors.black12 : Colors.black.withValues(alpha: 0.02),
      contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.05)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }
}
