import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemeMode { light, dark, system }

late SharedPreferences sharedPrefs;

Future<void> initPrefs() async {
  sharedPrefs = await SharedPreferences.getInstance();
}

class AppSettings {
  const AppSettings({
    this.locale = const Locale('en'),
    this.themeMode = AppThemeMode.system,
    this.onboardingDone = false,
    this.cameraInstructionsSeen = false,
    this.gridOverlay = false,
    this.flashDefault = 'off',
    this.modelName = 'NumiIT-Stub',
    this.modelVersion = '1.0.0-stub',
  });

  final Locale locale;
  final AppThemeMode themeMode;
  final bool onboardingDone;
  final bool cameraInstructionsSeen;
  final bool gridOverlay;
  final String flashDefault;
  final String modelName;
  final String modelVersion;

  AppSettings copyWith({
    Locale? locale,
    AppThemeMode? themeMode,
    bool? onboardingDone,
    bool? cameraInstructionsSeen,
    bool? gridOverlay,
    String? flashDefault,
    String? modelName,
    String? modelVersion,
  }) {
    return AppSettings(
      locale: locale ?? this.locale,
      themeMode: themeMode ?? this.themeMode,
      onboardingDone: onboardingDone ?? this.onboardingDone,
      cameraInstructionsSeen:
          cameraInstructionsSeen ?? this.cameraInstructionsSeen,
      gridOverlay: gridOverlay ?? this.gridOverlay,
      flashDefault: flashDefault ?? this.flashDefault,
      modelName: modelName ?? this.modelName,
      modelVersion: modelVersion ?? this.modelVersion,
    );
  }
}

class SettingsNotifier extends Notifier<AppSettings> {
  static const _keyLocale = 'locale';
  static const _keyTheme = 'theme';
  static const _keyOnboarding = 'onboarding_done';
  static const _keyCameraInstr = 'camera_instructions';
  static const _keyGrid = 'grid_overlay';
  static const _keyFlash = 'flash_default';

  @override
  AppSettings build() {
    return _loadSync();
  }

  AppSettings _loadSync() {
    final localeCode = sharedPrefs.getString(_keyLocale) ?? 'en';
    final themeIdx = sharedPrefs.getInt(_keyTheme) ?? 2;
    return AppSettings(
      locale: Locale(localeCode),
      themeMode: AppThemeMode.values[themeIdx.clamp(0, 2)],
      onboardingDone: sharedPrefs.getBool(_keyOnboarding) ?? false,
      cameraInstructionsSeen: sharedPrefs.getBool(_keyCameraInstr) ?? false,
      gridOverlay: sharedPrefs.getBool(_keyGrid) ?? false,
      flashDefault: sharedPrefs.getString(_keyFlash) ?? 'off',
      modelName: 'NumiIT-Stub',
      modelVersion: '1.0.0-stub',
    );
  }

  Future<void> setLocale(Locale locale) async {
    await sharedPrefs.setString(_keyLocale, locale.languageCode);
    state = state.copyWith(locale: locale);
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    await sharedPrefs.setInt(_keyTheme, mode.index);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> completeOnboarding() async {
    await sharedPrefs.setBool(_keyOnboarding, true);
    state = state.copyWith(onboardingDone: true);
  }

  Future<void> setCameraInstructionsSeen() async {
    await sharedPrefs.setBool(_keyCameraInstr, true);
    state = state.copyWith(cameraInstructionsSeen: true);
  }

  Future<void> setGridOverlay(bool value) async {
    await sharedPrefs.setBool(_keyGrid, value);
    state = state.copyWith(gridOverlay: value);
  }

  void setModelInfo(String name, String version) {
    state = state.copyWith(modelName: name, modelVersion: version);
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);
