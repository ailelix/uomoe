import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
          showCompletedTodos == other.showCompletedTodos;

  @override
  int get hashCode => Object.hash(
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
  );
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
}

/// Global reactive settings provider, overridden with pre-loaded preferences in
/// `main.dart`.
final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettingsState>(
      AppSettingsNotifier.new,
    );
