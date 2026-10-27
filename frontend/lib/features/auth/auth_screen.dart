import 'dart:async';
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
  final _otpFormKey = GlobalKey<FormState>();

  // Registration Step: 0 = Input Details, 1 = Verify OTP
  int _registerStep = 0;

  // Login Form Controllers
  final _loginIdentifierController = TextEditingController();
  final _loginPasswordController = TextEditingController();

  // Registration Form Controllers
  final _registerNameController = TextEditingController();
  final _registerMobileController = TextEditingController();
  final _registerEmailController = TextEditingController();
  final _registerPasswordController = TextEditingController();
  final _registerConfirmPasswordController = TextEditingController();
  final _otpController = TextEditingController();

  // Password Visibility
  bool _obscureLoginPassword = true;
  bool _obscureRegisterPassword = true;
  bool _obscureRegisterConfirmPassword = true;

  // Loading & State
  bool _isLoading = false;
  String? _errorMessage;
  String? _pendingMobile;
  String? _devOtp;
  int _resendCountdown = 60;
  Timer? _countdownTimer;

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
          _registerStep = 0;
        });
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _tabController.dispose();
    _loginIdentifierController.dispose();
    _loginPasswordController.dispose();
    _registerNameController.dispose();
    _registerMobileController.dispose();
    _registerEmailController.dispose();
    _registerPasswordController.dispose();
    _registerConfirmPasswordController.dispose();
    _otpController.dispose();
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

  String _maskMobile(String mobile) {
    if (mobile.length < 8) return mobile;
    final prefix = mobile.length > 5 ? mobile.substring(0, 5) : mobile.substring(0, 3);
    final suffix = mobile.substring(mobile.length - 3);
    return '$prefix*****$suffix';
  }

  void _startCountdownTimer() {
    setState(() => _resendCountdown = 60);
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendCountdown > 1) {
        if (mounted) setState(() => _resendCountdown--);
      } else {
        timer.cancel();
        if (mounted) setState(() => _resendCountdown = 0);
      }
    });
  }

  void _navigateAfterAuth() {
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

  Future<void> _handleSendRegistrationOtp() async {
    if (!_registerFormKey.currentState!.validate()) return;

    final rawMobile = _registerMobileController.text.trim();
    final normalizedMobile = _normalizeMobile(rawMobile);

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final res = await ref.read(authProvider.notifier).sendOtp(normalizedMobile);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res != null) {
      final devOtp = res['dev_otp'] as String?;
      setState(() {
        _pendingMobile = normalizedMobile;
        _devOtp = devOtp;
        _registerStep = 1;
        _otpController.clear();
      });
      _startCountdownTimer();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            devOtp != null
                ? 'Demo OTP generated: $devOtp (Development Mode)'
                : 'OTP verification code sent to ${_maskMobile(normalizedMobile)}',
          ),
          backgroundColor: AppColors.primaryMid,
          duration: const Duration(seconds: 4),
        ),
      );
    } else {
      final authError = ref.read(authProvider).error;
      _showError(authError ?? 'Failed to send verification code. Please try again.');
    }
  }

  Future<void> _handleResendOtp() async {
    if (_resendCountdown > 0 || _pendingMobile == null) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final res = await ref.read(authProvider.notifier).sendOtp(_pendingMobile!);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res != null) {
      final devOtp = res['dev_otp'] as String?;
      setState(() {
        _devOtp = devOtp;
      });
      _startCountdownTimer();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            devOtp != null
                ? 'New Demo OTP: $devOtp'
                : 'New verification code sent to ${_maskMobile(_pendingMobile!)}',
          ),
          backgroundColor: AppColors.primaryMid,
        ),
      );
    } else {
      final authError = ref.read(authProvider).error;
      _showError(authError ?? 'Failed to resend OTP. Please try again later.');
    }
  }

  Future<void> _handleVerifyAndRegister() async {
    if (!_otpFormKey.currentState!.validate()) return;
    if (_pendingMobile == null) {
      _showError('Registration session expired. Please restart registration.');
      setState(() => _registerStep = 0);
      return;
    }

    final otp = _otpController.text.trim();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final verified = await ref.read(authProvider.notifier).verifyOtp(_pendingMobile!, otp);
    if (!mounted) return;

    if (!verified) {
      setState(() => _isLoading = false);
      final authError = ref.read(authProvider).error;
      _showError(authError ?? 'Invalid or expired OTP code.');
      return;
    }

    final name = _registerNameController.text.trim();
    final password = _registerPasswordController.text;
    final optionalEmail = _registerEmailController.text.trim().isNotEmpty
        ? _registerEmailController.text.trim()
        : null;

    final registered = await ref.read(authProvider.notifier).registerWithMobile(
          name: name,
          password: password,
          email: optionalEmail,
        );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (registered) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Account verified and created successfully! Welcome, $name.'),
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
          'For institutional security, password recovery is managed by your system administrator. Please contact admin1@numiit.org or create a new user account with your verified mobile number.',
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
      backgroundColor: isDark ? AppColors.primaryDark : AppColors.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: isDark ? Colors.white : AppColors.textPrimary),
          onPressed: () {
            if (_registerStep == 1) {
              setState(() {
                _registerStep = 0;
                _errorMessage = null;
              });
            } else if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 440),
            padding: const EdgeInsets.all(28),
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
                  tabs: const [
                    Tab(text: 'Sign In'),
                    Tab(text: 'Create Account'),
                  ],
                ),
                const SizedBox(height: 24),
                AnimatedSize(
                  duration: const Duration(milliseconds: 250),
                  child: [
                    _buildSignInForm(),
                    _registerStep == 0 ? _buildRegistrationStep1() : _buildRegistrationStep2Otp(),
                  ][_tabController.index],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(child: Divider(color: Colors.white10)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text('OR', style: AppTypography.body(11, color: AppColors.textSecondary)),
                    ),
                    const Expanded(child: Divider(color: Colors.white10)),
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
                  icon: Image.network(
                    'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c1/Google_%22G%22_logo.svg/24px-Google_%22G%22_logo.svg.png',
                    height: 20,
                    width: 20,
                    errorBuilder: (_, __, ___) => const Icon(Icons.g_mobiledata, color: Colors.blue),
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
              hintText: '+91 98765 43210 or admin1@numiit.org',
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
  // Tab 2 - Step 1: Registration Form
  // ---------------------------------------------------------------------------

  Widget _buildRegistrationStep1() {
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
            decoration: _inputDecoration('Mobile Number', Icons.phone_android_outlined).copyWith(
              hintText: '+91 98765 43210',
              hintStyle: TextStyle(
                color: isDark ? Colors.white24 : Colors.black26,
                fontSize: 12,
              ),
              helperText: 'Indian (10 digits) or International (+E.164)',
              helperStyle: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) return 'Mobile number is required';
              final digits = val.replaceAll(RegExp(r'\D'), '');
              if (digits.length < 10) return 'Must be at least 10 digits';
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _registerEmailController,
            keyboardType: TextInputType.emailAddress,
            style: TextStyle(color: isDark ? Colors.white : AppColors.textPrimary),
            decoration: _inputDecoration('Email (Optional)', Icons.email_outlined).copyWith(
              hintText: 'user@example.com',
              hintStyle: TextStyle(
                color: isDark ? Colors.white24 : Colors.black26,
                fontSize: 12,
              ),
            ),
            validator: (val) {
              if (val != null && val.trim().isNotEmpty) {
                if (!val.contains('@') || !val.contains('.')) {
                  return 'Enter a valid email address';
                }
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _registerPasswordController,
            obscureText: _obscureRegisterPassword,
            style: TextStyle(color: isDark ? Colors.white : AppColors.textPrimary),
            decoration: _inputDecoration('Password (min 6 chars)', Icons.lock_outline).copyWith(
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
              if (val.length < 6) return 'Password must be at least 6 characters';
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
            onPressed: _isLoading ? null : _handleSendRegistrationOtp,
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryDark),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.send_outlined, size: 18),
                      const SizedBox(width: 8),
                      Text('Send Verification OTP', style: AppTypography.body(15, weight: FontWeight.bold)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 2 - Step 2: OTP Verification & Registration Finalization
  // ---------------------------------------------------------------------------

  Widget _buildRegistrationStep2Otp() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final masked = _pendingMobile != null ? _maskMobile(_pendingMobile!) : '';

    return Form(
      key: _otpFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Step Header
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, size: 16),
                color: AppColors.accent,
                onPressed: () => setState(() {
                  _registerStep = 0;
                  _errorMessage = null;
                }),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Verify Mobile Number',
                      style: AppTypography.body(15, color: isDark ? Colors.white : AppColors.textPrimary, weight: FontWeight.bold),
                    ),
                    Text(
                      'Code sent to $masked',
                      style: AppTypography.body(12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _registerStep = 0;
                  _errorMessage = null;
                }),
                child: const Text('Edit', style: TextStyle(color: AppColors.accent, fontSize: 13)),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Development Demo Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.info_outline, color: AppColors.accent, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'Development Demo Notice',
                      style: AppTypography.body(13, color: AppColors.accent, weight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'In production, this OTP is dispatched via an SMS gateway to your mobile carrier.',
                  style: AppTypography.body(11, color: isDark ? Colors.white70 : AppColors.textSecondary),
                ),
                if (_devOtp != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Text('Demo Code: ', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          Text(
                            _devOtp!,
                            style: AppTypography.body(16, color: AppColors.accent, weight: FontWeight.w800),
                          ),
                        ],
                      ),
                      InkWell(
                        onTap: () {
                          _otpController.text = _devOtp!;
                          HapticFeedback.lightImpact();
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.accent, width: 1),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.touch_app, size: 14, color: AppColors.accent),
                              SizedBox(width: 4),
                              Text(
                                'Auto-Fill',
                                style: TextStyle(fontSize: 11, color: AppColors.accent, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          // OTP Input Field
          TextFormField(
            controller: _otpController,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            style: const TextStyle(
              fontSize: 24,
              letterSpacing: 10,
              fontWeight: FontWeight.bold,
              color: AppColors.accent,
            ),
            decoration: InputDecoration(
              labelText: '6-Digit Verification Code',
              labelStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 13, letterSpacing: 0),
              prefixIcon: const Icon(Icons.password_outlined, color: AppColors.accent, size: 20),
              filled: true,
              fillColor: isDark ? Colors.black26 : Colors.black.withValues(alpha: 0.03),
              contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.accent, width: 2),
              ),
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) return 'Enter the 6-digit verification code';
              if (val.trim().length != 6) return 'Code must be 6 digits';
              return null;
            },
          ),
          const SizedBox(height: 16),

          // Resend Cooldown Timer
          Center(
            child: _resendCountdown > 0
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.timer_outlined, size: 16, color: AppColors.textSecondary),
                      const SizedBox(width: 6),
                      Text(
                        'Resend OTP in ${_resendCountdown}s',
                        style: AppTypography.body(12, color: AppColors.textSecondary),
                      ),
                    ],
                  )
                : TextButton.icon(
                    icon: const Icon(Icons.refresh_outlined, size: 16, color: AppColors.accent),
                    label: const Text('Resend OTP Code', style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold)),
                    onPressed: _isLoading ? null : _handleResendOtp,
                  ),
          ),
          const SizedBox(height: 20),

          // Submit Button
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: AppColors.primaryDark,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            onPressed: _isLoading ? null : _handleVerifyAndRegister,
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryDark),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.verified_user_outlined, size: 18),
                      const SizedBox(width: 8),
                      Text('Verify & Create Account', style: AppTypography.body(15, weight: FontWeight.bold)),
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
