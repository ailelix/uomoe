import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:uomoe/features/notifications/notification_model.dart';

import 'app_settings.dart';

/// Provides the pre-loaded [SharedPreferences] instance.
///
/// Must be overridden in `ProviderScope` at startup (or in tests).
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(
    'sharedPreferencesProvider must be overridden before use.',
  ),
);

/// Immutable snapshot of all values managed by [AppSettings].
@immutable
class AppSettingsState {
  const AppSettingsState({
    required this.acceptedDisclaimerVersion,
    required this.onboardingCompleted,
    required this.courseLayout,
    required this.courseOverrides,
    required this.messagesTimeline,
    required this.theme,
    required this.locale,
    required this.font,
    required this.textScale,
    required this.uiScale,
    required this.seedColor,
    required this.reduceMotion,
    required this.enabledFeatures,
    required this.showCompletedTodos,
    required this.updateAutoCheck,
    required this.updateSkippedVersion,
    required this.updateDismissedDate,
    this.notificationsEnabled = false,
    this.notifyDue = true,
    this.notifyInbox = true,
    this.notifyAnnouncements = true,
    this.dueLeads = AppSettings.defaultDueLeads,
  });

  factory AppSettingsState.fromSettings(AppSettings settings) {
    return AppSettingsState(
      acceptedDisclaimerVersion: settings.acceptedDisclaimerVersion,
      onboardingCompleted: settings.onboardingCompleted,
      courseLayout: settings.courseLayout,
      courseOverrides: settings.courseOverrides,
      messagesTimeline: settings.messagesTimeline,
      theme: settings.theme,
      locale: settings.locale,
      font: settings.font,
      textScale: settings.textScale,
      uiScale: settings.uiScale,
      seedColor: settings.seedColor,
      reduceMotion: settings.reduceMotion,
      enabledFeatures: settings.enabledFeatures,
      showCompletedTodos: settings.showCompletedTodos,
      updateAutoCheck: settings.updateAutoCheck,
      updateSkippedVersion: settings.updateSkippedVersion,
      updateDismissedDate: settings.updateDismissedDate,
      notificationsEnabled: settings.notificationsEnabled,
      notifyDue: settings.notifyDue,
      notifyInbox: settings.notifyInbox,
      notifyAnnouncements: settings.notifyAnnouncements,
      dueLeads: Set.unmodifiable(settings.dueLeads),
    );
  }

  final int? acceptedDisclaimerVersion;
  final bool onboardingCompleted;
  final CourseLayout courseLayout;
  final List<CourseOverride> courseOverrides;
  final bool messagesTimeline;
  final ThemePref theme;
  final LocalePref locale;
  final FontPref font;
  final double textScale;
  final double uiScale;
  final SeedColorPref seedColor;
  final bool reduceMotion;
  final List<String> enabledFeatures;
  final bool showCompletedTodos;
  final bool updateAutoCheck;
  final String? updateSkippedVersion;
  final String? updateDismissedDate;
  final bool notificationsEnabled;
  final bool notifyDue;
  final bool notifyInbox;
  final bool notifyAnnouncements;
  final Set<DueLead> dueLeads;

  AppSettingsState copyWith({
    int? Function()? acceptedDisclaimerVersion,
    bool? onboardingCompleted,
    CourseLayout? courseLayout,
    List<CourseOverride>? courseOverrides,
    bool? messagesTimeline,
    ThemePref? theme,
    LocalePref? locale,
    FontPref? font,
    double? textScale,
    double? uiScale,
    SeedColorPref? seedColor,
    bool? reduceMotion,
    List<String>? enabledFeatures,
    bool? showCompletedTodos,
    bool? updateAutoCheck,
    String? Function()? updateSkippedVersion,
    String? Function()? updateDismissedDate,
    bool? notificationsEnabled,
    bool? notifyDue,
    bool? notifyInbox,
    bool? notifyAnnouncements,
    Set<DueLead>? dueLeads,
  }) {
    return AppSettingsState(
      acceptedDisclaimerVersion: acceptedDisclaimerVersion != null
          ? acceptedDisclaimerVersion()
          : this.acceptedDisclaimerVersion,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      courseLayout: courseLayout ?? this.courseLayout,
      courseOverrides: courseOverrides ?? this.courseOverrides,
      messagesTimeline: messagesTimeline ?? this.messagesTimeline,
      theme: theme ?? this.theme,
      locale: locale ?? this.locale,
      font: font ?? this.font,
      textScale: textScale ?? this.textScale,
      uiScale: uiScale ?? this.uiScale,
      seedColor: seedColor ?? this.seedColor,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      enabledFeatures: enabledFeatures ?? this.enabledFeatures,
      showCompletedTodos: showCompletedTodos ?? this.showCompletedTodos,
      updateAutoCheck: updateAutoCheck ?? this.updateAutoCheck,
      updateSkippedVersion: updateSkippedVersion != null
          ? updateSkippedVersion()
          : this.updateSkippedVersion,
      updateDismissedDate: updateDismissedDate != null
          ? updateDismissedDate()
          : this.updateDismissedDate,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      notifyDue: notifyDue ?? this.notifyDue,
      notifyInbox: notifyInbox ?? this.notifyInbox,
      notifyAnnouncements: notifyAnnouncements ?? this.notifyAnnouncements,
      dueLeads: dueLeads ?? this.dueLeads,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSettingsState &&
          acceptedDisclaimerVersion == other.acceptedDisclaimerVersion &&
          onboardingCompleted == other.onboardingCompleted &&
          courseLayout == other.courseLayout &&
          listEquals(courseOverrides, other.courseOverrides) &&
          messagesTimeline == other.messagesTimeline &&
          theme == other.theme &&
          locale == other.locale &&
          font == other.font &&
          textScale == other.textScale &&
          uiScale == other.uiScale &&
          seedColor == other.seedColor &&
          reduceMotion == other.reduceMotion &&
          listEquals(enabledFeatures, other.enabledFeatures) &&
          showCompletedTodos == other.showCompletedTodos &&
          updateAutoCheck == other.updateAutoCheck &&
          updateSkippedVersion == other.updateSkippedVersion &&
          updateDismissedDate == other.updateDismissedDate &&
          notificationsEnabled == other.notificationsEnabled &&
          notifyDue == other.notifyDue &&
          notifyInbox == other.notifyInbox &&
          notifyAnnouncements == other.notifyAnnouncements &&
          setEquals(dueLeads, other.dueLeads);

  @override
  int get hashCode => Object.hashAll([
    acceptedDisclaimerVersion,
    onboardingCompleted,
    courseLayout,
    Object.hashAll(courseOverrides),
    messagesTimeline,
    theme,
    locale,
    font,
    textScale,
    uiScale,
    seedColor,
    reduceMotion,
    Object.hashAll(enabledFeatures),
    showCompletedTodos,
    updateAutoCheck,
    updateSkippedVersion,
    updateDismissedDate,
    notificationsEnabled,
    notifyDue,
    notifyInbox,
    notifyAnnouncements,
    Object.hashAllUnordered(dueLeads),
  ]);
}

/// Reactive Riverpod notifier backed by [AppSettings].
class AppSettingsNotifier extends Notifier<AppSettingsState> {
  AppSettingsNotifier([this._overrideSettings]);

  final AppSettings? _overrideSettings;
  late AppSettings _settings;

  @override
  AppSettingsState build() {
    _settings =
        _overrideSettings ?? AppSettings(ref.watch(sharedPreferencesProvider));
    return AppSettingsState.fromSettings(_settings);
  }

  Future<void> setAcceptedDisclaimerVersion(int? version) async {
    await _settings.setAcceptedDisclaimerVersion(version);
    state = state.copyWith(acceptedDisclaimerVersion: () => version);
  }

  Future<void> setOnboardingCompleted(bool value) async {
    await _settings.setOnboardingCompleted(value);
    state = state.copyWith(onboardingCompleted: value);
  }

  Future<void> setCourseLayout(CourseLayout value) async {
    await _settings.setCourseLayout(value);
    state = state.copyWith(courseLayout: value);
  }

  Future<void> setCourseOverrides(List<CourseOverride> overrides) async {
    final copy = List<CourseOverride>.unmodifiable(overrides);
    await _settings.setCourseOverrides(copy);
    state = state.copyWith(courseOverrides: copy);
  }

  Future<void> setMessagesTimeline(bool value) async {
    await _settings.setMessagesTimeline(value);
    state = state.copyWith(messagesTimeline: value);
  }

  Future<void> setTheme(ThemePref value) async {
    await _settings.setTheme(value);
    state = state.copyWith(theme: value);
  }

  Future<void> setLocale(LocalePref value) async {
    await _settings.setLocale(value);
    state = state.copyWith(locale: value);
  }

  Future<void> setFont(FontPref value) async {
    await _settings.setFont(value);
    state = state.copyWith(font: value);
  }

  Future<void> setTextScale(double value) async {
    final clamped = clampTextScale(value);
    await _settings.setTextScale(clamped);
    state = state.copyWith(textScale: clamped);
  }

  Future<void> setUiScale(double value) async {
    final clamped = clampUiScale(value);
    await _settings.setUiScale(clamped);
    state = state.copyWith(uiScale: clamped);
  }

  Future<void> setSeedColor(SeedColorPref value) async {
    await _settings.setSeedColor(value);
    state = state.copyWith(seedColor: value);
  }

  Future<void> setReduceMotion(bool value) async {
    await _settings.setReduceMotion(value);
    state = state.copyWith(reduceMotion: value);
  }

  Future<void> setEnabledFeatures(List<String> featureIds) async {
    final copy = List<String>.unmodifiable(featureIds);
    await _settings.setEnabledFeatures(copy);
    state = state.copyWith(enabledFeatures: copy);
  }

  Future<void> setShowCompletedTodos(bool value) async {
    await _settings.setShowCompletedTodos(value);
    state = state.copyWith(showCompletedTodos: value);
  }

  Future<void> setUpdateAutoCheck(bool value) async {
    await _settings.setUpdateAutoCheck(value);
    state = state.copyWith(updateAutoCheck: value);
  }

  Future<void> setUpdateSkippedVersion(String? version) async {
    await _settings.setUpdateSkippedVersion(version);
    state = state.copyWith(updateSkippedVersion: () => version);
  }

  Future<void> setUpdateDismissedDate(String? date) async {
    await _settings.setUpdateDismissedDate(date);
    state = state.copyWith(updateDismissedDate: () => date);
  }

  Future<void> setNotificationsEnabled(bool value) async {
    await _settings.setNotificationsEnabled(value);
    state = state.copyWith(notificationsEnabled: value);
  }

  Future<void> setNotifyDue(bool value) async {
    await _settings.setNotifyDue(value);
    state = state.copyWith(notifyDue: value);
  }

  Future<void> setNotifyInbox(bool value) async {
    await _settings.setNotifyInbox(value);
    state = state.copyWith(notifyInbox: value);
  }

  Future<void> setNotifyAnnouncements(bool value) async {
    await _settings.setNotifyAnnouncements(value);
    state = state.copyWith(notifyAnnouncements: value);
  }

  Future<void> setDueLeads(Set<DueLead> leads) async {
    final copy = Set<DueLead>.unmodifiable(leads);
    await _settings.setDueLeads(copy);
    state = state.copyWith(dueLeads: copy);
  }
}

/// Global reactive settings provider, overridden with pre-loaded preferences in
/// `main.dart`.
final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettingsState>(
      AppSettingsNotifier.new,
    );
