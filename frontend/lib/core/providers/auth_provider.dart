import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class AuthState {
  final bool isAuthenticated;
  final String? email;
  final String? displayName;
  final String? photoUrl;
  final String? otpCode; // Saved OTP code in state for verification
  final String role;
  final String? ssoProvider;

  const AuthState({
    this.isAuthenticated = false,
    this.email,
    this.displayName,
    this.photoUrl,
    this.otpCode,
    this.role = 'user',
    this.ssoProvider,
  });

  AuthState copyWith({
    bool? isAuthenticated,
    String? email,
    String? displayName,
    String? photoUrl,
    String? otpCode,
    String? role,
    String? ssoProvider,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      otpCode: otpCode ?? this.otpCode,
      role: role ?? this.role,
      ssoProvider: ssoProvider ?? this.ssoProvider,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._ref) : super(const AuthState()) {
    _loadAuth();
  }

  final Ref _ref;

  static const _keyIsAuth = 'auth_is_authenticated';
  static const _keyEmail = 'auth_email';
  static const _keyName = 'auth_name';
  static const _keyRole = 'auth_role';
  static const _keySso = 'auth_sso_provider';

  Future<void> _loadAuth() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    final isAuth = prefs.getBool(_keyIsAuth) ?? false;

    if (isAuth && token != null && token.isNotEmpty) {
      try {
        final userProfile = await _ref.read(apiServiceProvider).getCurrentUser();
        final email = userProfile['email'] as String? ?? prefs.getString(_keyEmail) ?? '';
        final name = userProfile['name'] as String? ?? prefs.getString(_keyName) ?? '';
        final role = userProfile['role'] as String? ?? prefs.getString(_keyRole) ?? 'user';
        final sso = userProfile['sso_provider'] as String? ?? prefs.getString(_keySso);

        await prefs.setString(_keyRole, role);
        if (sso != null) {
          await prefs.setString(_keySso, sso);
        } else {
          await prefs.remove(_keySso);
        }

        state = AuthState(
          isAuthenticated: true,
          email: email,
          displayName: name,
          photoUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=$name',
          role: role,
          ssoProvider: sso,
        );
      } catch (e) {
        if (kDebugMode) {
          print('Load auth profile error: $e');
        }
        
        final errorString = e.toString().toLowerCase();
        if (errorString.contains('401') || errorString.contains('403') || errorString.contains('unauthorized')) {
          await logout();
        } else {
          final email = prefs.getString(_keyEmail) ?? '';
          final name = prefs.getString(_keyName) ?? '';
          final role = prefs.getString(_keyRole) ?? 'user';
          final sso = prefs.getString(_keySso);

          state = AuthState(
            isAuthenticated: true,
            email: email,
            displayName: name,
            photoUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=$name',
            role: role,
            ssoProvider: sso,
          );
        }
      }
    } else {
      state = const AuthState();
    }
  }

  Future<bool> login(String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || password.length < 6) return false;

    try {
      final token = await _ref.read(apiServiceProvider).login(cleanEmail, password);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', token);
      await prefs.setBool(_keyIsAuth, true);

      // Fetch user details
      final userProfile = await _ref.read(apiServiceProvider).getCurrentUser();
      final name = userProfile['name'] as String? ?? cleanEmail.split('@').first;
      final role = userProfile['role'] as String? ?? 'user';
      final sso = userProfile['sso_provider'] as String?;

      await prefs.setString(_keyEmail, cleanEmail);
      await prefs.setString(_keyName, name);
      await prefs.setString(_keyRole, role);
      if (sso != null) {
        await prefs.setString(_keySso, sso);
      } else {
        await prefs.remove(_keySso);
      }

      state = AuthState(
        isAuthenticated: true,
        email: cleanEmail,
        displayName: name,
        photoUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=$name',
        role: role,
        ssoProvider: sso,
      );
      return true;
    } catch (e) {
      if (kDebugMode) {
        print('Login error: $e');
      }
      return false;
    }
  }

  Future<bool> register(String name, String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = name.trim();
    if (cleanEmail.isEmpty || password.length < 6 || cleanName.isEmpty) return false;

    try {
      final token = await _ref.read(apiServiceProvider).register(cleanName, cleanEmail, password);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', token);
      await prefs.setBool(_keyIsAuth, true);
      await prefs.setString(_keyEmail, cleanEmail);
      await prefs.setString(_keyName, cleanName);
      await prefs.setString(_keyRole, 'user');

      state = AuthState(
        isAuthenticated: true,
        email: cleanEmail,
        displayName: cleanName,
        photoUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=$cleanName',
        role: 'user',
      );
      return true;
    } catch (e) {
      if (kDebugMode) {
        print('Register error: $e');
      }
      return false;
    }
  }

  Future<String> generateAndSendOtp(String email) async {
    final random = Random();
    final otp = (100000 + random.nextInt(900000)).toString();

    state = state.copyWith(otpCode: otp);
    return otp;
  }

  bool verifyOtp(String enteredOtp) {
    return state.otpCode != null && state.otpCode == enteredOtp.trim();
  }

  Future<bool> resetPassword(String email, String newPassword) async {
    state = state.copyWith(otpCode: null);
    return true;
  }

  Future<bool> loginWithGoogle() async {
    try {
      final googleSignIn = GoogleSignIn(
        clientId: const String.fromEnvironment('GOOGLE_CLIENT_ID', defaultValue: '347777432422-561d2jndftafgplavfeimck4j8v2ahmc.apps.googleusercontent.com'),
      );
      
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) return false;

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken;
      if (idToken == null) return false;

      // Send the real idToken to the backend
      final token = await _ref.read(apiServiceProvider).loginWithGoogleSSO(idToken);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', token);
      await prefs.setBool(_keyIsAuth, true);

      // Fetch user details
      final userProfile = await _ref.read(apiServiceProvider).getCurrentUser();
      final cleanGmail = userProfile['email'] as String? ?? googleUser.email;
      final name = userProfile['name'] as String? ?? cleanGmail.split('@').first;
      final role = userProfile['role'] as String? ?? 'user';
      final sso = userProfile['sso_provider'] as String?;

      await prefs.setString(_keyEmail, cleanGmail);
      await prefs.setString(_keyName, name);
      await prefs.setString(_keyRole, role);
      if (sso != null) {
        await prefs.setString(_keySso, sso);
      } else {
        await prefs.remove(_keySso);
      }

      state = AuthState(
        isAuthenticated: true,
        email: cleanGmail,
        displayName: name,
        photoUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=$name',
        role: role,
        ssoProvider: sso,
      );
      return true;
    } catch (e) {
      if (kDebugMode) {
        print('Google SSO error: $e');
      }
      return false;
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove(_keyIsAuth);
    await prefs.remove(_keyEmail);
    await prefs.remove(_keyName);
    await prefs.remove(_keyRole);
    await prefs.remove(_keySso);

    state = const AuthState();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) => AuthNotifier(ref));

