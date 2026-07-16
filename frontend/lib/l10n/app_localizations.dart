import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_gu.dart';
import 'app_localizations_hi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('gu'),
    Locale('hi')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'NumiIT'**
  String get appTitle;

  /// No description provided for @scanNow.
  ///
  /// In en, this message translates to:
  /// **'Scan Now'**
  String get scanNow;

  /// No description provided for @browseHistory.
  ///
  /// In en, this message translates to:
  /// **'Browse History'**
  String get browseHistory;

  /// No description provided for @detectingScript.
  ///
  /// In en, this message translates to:
  /// **'Detecting script regions...'**
  String get detectingScript;

  /// No description provided for @translationResult.
  ///
  /// In en, this message translates to:
  /// **'Translation Result'**
  String get translationResult;

  /// No description provided for @saveToHistory.
  ///
  /// In en, this message translates to:
  /// **'Save to History'**
  String get saveToHistory;

  /// No description provided for @scanAgain.
  ///
  /// In en, this message translates to:
  /// **'Scan Again'**
  String get scanAgain;

  /// No description provided for @confidence.
  ///
  /// In en, this message translates to:
  /// **'Confidence'**
  String get confidence;

  /// No description provided for @detectedScript.
  ///
  /// In en, this message translates to:
  /// **'Detected Script'**
  String get detectedScript;

  /// No description provided for @originalInscription.
  ///
  /// In en, this message translates to:
  /// **'Original Inscription'**
  String get originalInscription;

  /// No description provided for @transliteration.
  ///
  /// In en, this message translates to:
  /// **'Transliteration'**
  String get transliteration;

  /// No description provided for @englishTranslation.
  ///
  /// In en, this message translates to:
  /// **'English Translation'**
  String get englishTranslation;

  /// No description provided for @scanACoin.
  ///
  /// In en, this message translates to:
  /// **'Scan a Coin'**
  String get scanACoin;

  /// No description provided for @helloResearcher.
  ///
  /// In en, this message translates to:
  /// **'Hello, Researcher'**
  String get helloResearcher;

  /// No description provided for @scanHistory.
  ///
  /// In en, this message translates to:
  /// **'Scan History'**
  String get scanHistory;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @noScansYet.
  ///
  /// In en, this message translates to:
  /// **'No scans yet. Tap Scan Now to start!'**
  String get noScansYet;

  /// No description provided for @analyzingInscription.
  ///
  /// In en, this message translates to:
  /// **'Analyzing Inscription'**
  String get analyzingInscription;

  /// No description provided for @translateAllRegions.
  ///
  /// In en, this message translates to:
  /// **'Translate All Regions'**
  String get translateAllRegions;

  /// No description provided for @gotIt.
  ///
  /// In en, this message translates to:
  /// **'Got It'**
  String get gotIt;

  /// No description provided for @onboardingTitle1.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get onboardingTitle1;

  /// No description provided for @onboardingDesc1.
  ///
  /// In en, this message translates to:
  /// **'Capture ancient coin inscriptions with your camera'**
  String get onboardingDesc1;

  /// No description provided for @onboardingTitle2.
  ///
  /// In en, this message translates to:
  /// **'Detect'**
  String get onboardingTitle2;

  /// No description provided for @onboardingDesc2.
  ///
  /// In en, this message translates to:
  /// **'AI identifies script regions and bounding boxes'**
  String get onboardingDesc2;

  /// No description provided for @onboardingTitle3.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get onboardingTitle3;

  /// No description provided for @onboardingDesc3.
  ///
  /// In en, this message translates to:
  /// **'Get transliteration and English translation instantly'**
  String get onboardingDesc3;

  /// No description provided for @guestMode.
  ///
  /// In en, this message translates to:
  /// **'Guest Mode'**
  String get guestMode;

  /// No description provided for @homeDashboard.
  ///
  /// In en, this message translates to:
  /// **'Home Dashboard'**
  String get homeDashboard;

  /// No description provided for @encyclopedia.
  ///
  /// In en, this message translates to:
  /// **'Encyclopedia'**
  String get encyclopedia;

  /// No description provided for @statistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statistics;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @aboutNumiIT.
  ///
  /// In en, this message translates to:
  /// **'About NumiIT'**
  String get aboutNumiIT;

  /// No description provided for @helpGuide.
  ///
  /// In en, this message translates to:
  /// **'Help & Guide'**
  String get helpGuide;

  /// No description provided for @logOut.
  ///
  /// In en, this message translates to:
  /// **'Log Out'**
  String get logOut;

  /// No description provided for @signInRegister.
  ///
  /// In en, this message translates to:
  /// **'Sign In / Register'**
  String get signInRegister;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @aboutDescription.
  ///
  /// In en, this message translates to:
  /// **'NumiIT v1.0.0 is an academic research application designed for automated Indic coin inscription detection, transliteration, and translation. Built for historians, researchers, and numismatic hobbyists.'**
  String get aboutDescription;

  /// No description provided for @helpStep1.
  ///
  /// In en, this message translates to:
  /// **'1. Fill the Camera overlay grid frame with the coin.'**
  String get helpStep1;

  /// No description provided for @helpStep2.
  ///
  /// In en, this message translates to:
  /// **'2. Provide sufficient even lighting and capture.'**
  String get helpStep2;

  /// No description provided for @helpStep3.
  ///
  /// In en, this message translates to:
  /// **'3. Wait for the AI pipeline step milestones.'**
  String get helpStep3;

  /// No description provided for @helpStep4.
  ///
  /// In en, this message translates to:
  /// **'4. Explore translations and read historical context.'**
  String get helpStep4;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @appLanguage.
  ///
  /// In en, this message translates to:
  /// **'App Language'**
  String get appLanguage;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @gridOverlay.
  ///
  /// In en, this message translates to:
  /// **'Grid overlay (camera)'**
  String get gridOverlay;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @detection.
  ///
  /// In en, this message translates to:
  /// **'Detection'**
  String get detection;

  /// No description provided for @confidenceThreshold.
  ///
  /// In en, this message translates to:
  /// **'Confidence threshold'**
  String get confidenceThreshold;

  /// No description provided for @mlModel.
  ///
  /// In en, this message translates to:
  /// **'ML Model'**
  String get mlModel;

  /// No description provided for @backend.
  ///
  /// In en, this message translates to:
  /// **'Backend'**
  String get backend;

  /// No description provided for @apiConnection.
  ///
  /// In en, this message translates to:
  /// **'API connection'**
  String get apiConnection;

  /// No description provided for @backendStatus.
  ///
  /// In en, this message translates to:
  /// **'Backend status'**
  String get backendStatus;

  /// No description provided for @checkingBackend.
  ///
  /// In en, this message translates to:
  /// **'Checking backend...'**
  String get checkingBackend;

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storage;

  /// No description provided for @savedScans.
  ///
  /// In en, this message translates to:
  /// **'Saved scans'**
  String get savedScans;

  /// No description provided for @items.
  ///
  /// In en, this message translates to:
  /// **'items'**
  String get items;

  /// No description provided for @clearAllHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear All History'**
  String get clearAllHistory;

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get export;

  /// No description provided for @exportAsCsv.
  ///
  /// In en, this message translates to:
  /// **'Export as CSV'**
  String get exportAsCsv;

  /// No description provided for @exportAsJson.
  ///
  /// In en, this message translates to:
  /// **'Export as JSON'**
  String get exportAsJson;

  /// No description provided for @administration.
  ///
  /// In en, this message translates to:
  /// **'Administration'**
  String get administration;

  /// No description provided for @adminConsole.
  ///
  /// In en, this message translates to:
  /// **'Admin Console'**
  String get adminConsole;

  /// No description provided for @accessDashboards.
  ///
  /// In en, this message translates to:
  /// **'Access user & system dashboards'**
  String get accessDashboards;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// No description provided for @credits.
  ///
  /// In en, this message translates to:
  /// **'Credits'**
  String get credits;

  /// No description provided for @creditsDesc.
  ///
  /// In en, this message translates to:
  /// **'Numismatic AI research — Indian coin inscriptions'**
  String get creditsDesc;

  /// No description provided for @researcher.
  ///
  /// In en, this message translates to:
  /// **'Researcher'**
  String get researcher;

  /// No description provided for @guestResearcher.
  ///
  /// In en, this message translates to:
  /// **'Guest Researcher'**
  String get guestResearcher;

  /// No description provided for @logInToSync.
  ///
  /// In en, this message translates to:
  /// **'Log in to sync search history'**
  String get logInToSync;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signIn;

  /// No description provided for @register.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get register;

  /// No description provided for @languageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Language Unavailable'**
  String get languageUnavailable;

  /// No description provided for @languageUnavailableDesc.
  ///
  /// In en, this message translates to:
  /// **'Only available in English and Hindi now, may be available in later updates with other languages.'**
  String get languageUnavailableDesc;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @clearAllHistoryConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear all history?'**
  String get clearAllHistoryConfirm;

  /// No description provided for @cannotBeUndone.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone.'**
  String get cannotBeUndone;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @galleryImport.
  ///
  /// In en, this message translates to:
  /// **'Gallery Import'**
  String get galleryImport;

  /// No description provided for @galleryImportDesc.
  ///
  /// In en, this message translates to:
  /// **'Upload image from your phone gallery'**
  String get galleryImportDesc;

  /// No description provided for @encyclopediaDesc.
  ///
  /// In en, this message translates to:
  /// **'Browse 6 historical Indic scripts'**
  String get encyclopediaDesc;

  /// No description provided for @statisticsDesc.
  ///
  /// In en, this message translates to:
  /// **'View script distribution & scans'**
  String get statisticsDesc;

  /// No description provided for @exportDataDesc.
  ///
  /// In en, this message translates to:
  /// **'Export your scan history as CSV'**
  String get exportDataDesc;

  /// No description provided for @exportData.
  ///
  /// In en, this message translates to:
  /// **'Export Data'**
  String get exportData;

  /// No description provided for @heroSubtitle.
  ///
  /// In en, this message translates to:
  /// **'AI-POWERED NUMISMATIC RESEARCH'**
  String get heroSubtitle;

  /// No description provided for @heroTitle.
  ///
  /// In en, this message translates to:
  /// **'Decode Ancient Coin\nInscriptions Instantly'**
  String get heroTitle;

  /// No description provided for @heroDesc.
  ///
  /// In en, this message translates to:
  /// **'Upload or scan any ancient Indian coin and our ML engine identifies the script, transliterates, and translates inscriptions from 6 historical writing systems.'**
  String get heroDesc;

  /// No description provided for @scriptsCount.
  ///
  /// In en, this message translates to:
  /// **'Scripts'**
  String get scriptsCount;

  /// No description provided for @speedLabel.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get speedLabel;

  /// No description provided for @scansPerWk.
  ///
  /// In en, this message translates to:
  /// **'Scans/Wk'**
  String get scansPerWk;

  /// No description provided for @webFooterDesc.
  ///
  /// In en, this message translates to:
  /// **'AI-driven ancient Indic inscription translation and historical numismatics portal.'**
  String get webFooterDesc;

  /// No description provided for @navigation.
  ///
  /// In en, this message translates to:
  /// **'NAVIGATION'**
  String get navigation;

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @resources.
  ///
  /// In en, this message translates to:
  /// **'RESOURCES'**
  String get resources;

  /// No description provided for @settingsAndTools.
  ///
  /// In en, this message translates to:
  /// **'Settings & Tools'**
  String get settingsAndTools;

  /// No description provided for @version100.
  ///
  /// In en, this message translates to:
  /// **'Version 1.0.0'**
  String get version100;

  /// No description provided for @creditsResearch.
  ///
  /// In en, this message translates to:
  /// **'Credits: Archaeological AI Research'**
  String get creditsResearch;

  /// No description provided for @copyright.
  ///
  /// In en, this message translates to:
  /// **'© 2026 NumiIT Research Project. All rights reserved.'**
  String get copyright;

  /// No description provided for @heritagePreservation.
  ///
  /// In en, this message translates to:
  /// **'Archaeological Heritage preservation'**
  String get heritagePreservation;

  /// No description provided for @loadingStatistics.
  ///
  /// In en, this message translates to:
  /// **'Loading statistics...'**
  String get loadingStatistics;

  /// No description provided for @errorLoadingStats.
  ///
  /// In en, this message translates to:
  /// **'Error loading statistics'**
  String get errorLoadingStats;

  /// No description provided for @unknownError.
  ///
  /// In en, this message translates to:
  /// **'Unknown error'**
  String get unknownError;

  /// No description provided for @noScanData.
  ///
  /// In en, this message translates to:
  /// **'No scan data yet'**
  String get noScanData;

  /// No description provided for @totalScans.
  ///
  /// In en, this message translates to:
  /// **'Total Scans'**
  String get totalScans;

  /// No description provided for @averageConfidence.
  ///
  /// In en, this message translates to:
  /// **'Average Confidence'**
  String get averageConfidence;

  /// No description provided for @topScript.
  ///
  /// In en, this message translates to:
  /// **'Top Script'**
  String get topScript;

  /// No description provided for @scriptsBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Scripts Breakdown'**
  String get scriptsBreakdown;

  /// No description provided for @scansThisWeekTitle.
  ///
  /// In en, this message translates to:
  /// **'Scans this Week'**
  String get scansThisWeekTitle;

  /// No description provided for @mon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get mon;

  /// No description provided for @tue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get tue;

  /// No description provided for @wed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get wed;

  /// No description provided for @thu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get thu;

  /// No description provided for @fri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get fri;

  /// No description provided for @sat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get sat;

  /// No description provided for @sun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get sun;

  /// No description provided for @sampleInscription.
  ///
  /// In en, this message translates to:
  /// **'Sample Inscription:'**
  String get sampleInscription;

  /// No description provided for @unicodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Unicode: '**
  String get unicodeLabel;

  /// No description provided for @thisWeek.
  ///
  /// In en, this message translates to:
  /// **'This Week'**
  String get thisWeek;

  /// No description provided for @thisMonth.
  ///
  /// In en, this message translates to:
  /// **'This Month'**
  String get thisMonth;

  /// No description provided for @mAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String mAgo(int minutes);

  /// No description provided for @hAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours}h ago'**
  String hAgo(int hours);

  /// No description provided for @dAgo.
  ///
  /// In en, this message translates to:
  /// **'{days}d ago'**
  String dAgo(int days);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'gu', 'hi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'gu':
      return AppLocalizationsGu();
    case 'hi':
      return AppLocalizationsHi();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
