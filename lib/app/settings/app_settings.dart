import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/features/notifications/notification_model.dart';

/// User-selected app theme preference (`appearance.theme`).
enum ThemePref { system, light, dark }

/// User-selected app locale preference (`appearance.locale`).
enum LocalePref { system, en, zh }

/// User-selected app font preference (`appearance.font`).
enum FontPref { notoSans, system }

/// User-selected theme seed colour preference (`appearance.seedColor`).
enum SeedColorPref {
  uomPurple,
  blue,
  teal,
  green,
  orange,
  red,
  pink,

  /// Near-monochrome: black accents in light mode, white in dark mode.
  mono,
  dynamic,
}

/// Minimum and maximum allowed values for text and UI scaling (spec §6.8).
const double minTextScale = 0.5;
const double maxTextScale = 1.5;
const double minUiScale = 0.75;
const double maxUiScale = 1.5;
const double scaleStep = 0.05;

double _clampAndSnapScale(
  double value, {
  required double min,
  required double max,
}) {
  if (value.isNaN) return 1.0;
  final clamped = value.clamp(min, max).toDouble();
  final steps = (clamped * 20).round();
  return (steps / 20).clamp(min, max).toDouble();
}

/// Clamps [value] to `[0.5, 1.5]` and snaps it to the nearest `0.05` step.
double clampTextScale(double value) =>
    _clampAndSnapScale(value, min: minTextScale, max: maxTextScale);

/// Clamps [value] to `[0.75, 1.5]` and snaps it to the nearest `0.05` step.
double clampUiScale(double value) =>
    _clampAndSnapScale(value, min: minUiScale, max: maxUiScale);

/// Course list display layout (`courses.layout`).
enum CourseLayout { list, card }

/// Per-course visibility and sort-order override (`courses.overrides`).
class CourseOverride {
  const CourseOverride({
    required this.courseId,
    required this.visible,
    required this.order,
  });

  final int courseId;
  final bool visible;
  final int order;

  Map<String, Object?> toJson() => {
    'courseId': courseId,
    'visible': visible,
    'order': order,
  };

  factory CourseOverride.fromJson(Map<String, Object?> json) {
    return CourseOverride(
      courseId: (json['courseId'] as num).toInt(),
      visible: json['visible'] as bool,
      order: (json['order'] as num).toInt(),
    );
  }

  CourseOverride copyWith({int? courseId, bool? visible, int? order}) {
    return CourseOverride(
      courseId: courseId ?? this.courseId,
      visible: visible ?? this.visible,
      order: order ?? this.order,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CourseOverride &&
          courseId == other.courseId &&
          visible == other.visible &&
          order == other.order;

  @override
  int get hashCode => Object.hash(courseId, visible, order);

  @override
  String toString() =>
      'CourseOverride(courseId: $courseId, visible: $visible, order: $order)';
}

/// Non-sensitive local preferences backed by [SharedPreferences] (spec §8).
class AppSettings {
  AppSettings(this._prefs);

  static const String keyDisclaimerAcceptedVersion =
      'disclaimer.acceptedVersion';
  static const String keyOnboardingCompleted = 'onboarding.completed';
  static const String keyCoursesLayout = 'courses.layout';
  static const String keyCoursesOverrides = 'courses.overrides';
  static const String keyMessagesTimeline = 'messages.timeline';
  static const String keyAppearanceTheme = 'appearance.theme';
  static const String keyAppearanceLocale = 'appearance.locale';
  static const String keyAppearanceFont = 'appearance.font';
  static const String keyAppearanceTextScale = 'appearance.textScale';
  static const String keyAppearanceUiScale = 'appearance.uiScale';
  static const String keyAppearanceSeedColor = 'appearance.seedColor';
  static const String keyAppearanceReduceMotion = 'appearance.reduceMotion';
  static const String keyFeaturesEnabled = 'features.enabled';
  static const String keyTodoShowCompleted = 'todo.showCompleted';
  static const String keyUpdateAutoCheck = 'update.autoCheck';
  static const String keyUpdateSkippedVersion = 'update.skippedVersion';
  static const String keyUpdateDismissedDate = 'update.dismissedDate';
  static const String keyNotificationsEnabled = 'notifications.enabled';
  static const String keyNotificationsDue = 'notifications.due';
  static const String keyNotificationsInbox = 'notifications.inbox';
  static const String keyNotificationsAnnouncements =
      'notifications.announcements';
  static const String keyNotificationsDueLeads = 'notifications.dueLeads';

  static const Set<DueLead> defaultDueLeads = {DueLead.oneDay, DueLead.oneHour};

  final SharedPreferences _prefs;

  int? get acceptedDisclaimerVersion =>
      _prefs.getInt(keyDisclaimerAcceptedVersion);

  Future<void> setAcceptedDisclaimerVersion(int? version) async {
    if (version == null) {
      await _prefs.remove(keyDisclaimerAcceptedVersion);
    } else {
      await _prefs.setInt(keyDisclaimerAcceptedVersion, version);
    }
  }

  bool get onboardingCompleted =>
      _prefs.getBool(keyOnboardingCompleted) ?? false;

  Future<void> setOnboardingCompleted(bool value) async {
    await _prefs.setBool(keyOnboardingCompleted, value);
  }

  CourseLayout get courseLayout => _enumByName(
    CourseLayout.values,
    _prefs.getString(keyCoursesLayout),
    CourseLayout.list,
  );

  Future<void> setCourseLayout(CourseLayout value) async {
    await _prefs.setString(keyCoursesLayout, value.name);
  }

  List<CourseOverride> get courseOverrides {
    final raw = _prefs.getString(keyCoursesOverrides);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return List<CourseOverride>.unmodifiable(
        decoded
            .whereType<Map>()
            .map(
              (entry) => CourseOverride.fromJson(
                entry.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList(),
      );
    } catch (_) {
      return const [];
    }
  }

  Future<void> setCourseOverrides(List<CourseOverride> overrides) async {
    final encoded = jsonEncode(overrides.map((e) => e.toJson()).toList());
    await _prefs.setString(keyCoursesOverrides, encoded);
  }

  bool get messagesTimeline => _prefs.getBool(keyMessagesTimeline) ?? false;

  Future<void> setMessagesTimeline(bool value) async {
    await _prefs.setBool(keyMessagesTimeline, value);
  }

  ThemePref get theme => _enumByName(
    ThemePref.values,
    _prefs.getString(keyAppearanceTheme),
    ThemePref.system,
  );

  Future<void> setTheme(ThemePref value) async {
    await _prefs.setString(keyAppearanceTheme, value.name);
  }

  LocalePref get locale => _enumByName(
    LocalePref.values,
    _prefs.getString(keyAppearanceLocale),
    LocalePref.system,
  );

  Future<void> setLocale(LocalePref value) async {
    await _prefs.setString(keyAppearanceLocale, value.name);
  }

  FontPref get font => _enumByName(
    FontPref.values,
    _prefs.getString(keyAppearanceFont),
    FontPref.notoSans,
  );

  Future<void> setFont(FontPref value) async {
    await _prefs.setString(keyAppearanceFont, value.name);
  }

  double get textScale => _readScale(keyAppearanceTextScale, clampTextScale);

  Future<void> setTextScale(double value) async {
    await _prefs.setDouble(keyAppearanceTextScale, clampTextScale(value));
  }

  double get uiScale => _readScale(keyAppearanceUiScale, clampUiScale);

  Future<void> setUiScale(double value) async {
    await _prefs.setDouble(keyAppearanceUiScale, clampUiScale(value));
  }

  SeedColorPref get seedColor => _enumByName(
    SeedColorPref.values,
    _prefs.getString(keyAppearanceSeedColor),
    SeedColorPref.uomPurple,
  );

  Future<void> setSeedColor(SeedColorPref value) async {
    await _prefs.setString(keyAppearanceSeedColor, value.name);
  }

  bool get reduceMotion => _prefs.getBool(keyAppearanceReduceMotion) ?? false;

  Future<void> setReduceMotion(bool value) async {
    await _prefs.setBool(keyAppearanceReduceMotion, value);
  }

  double _readScale(String key, double Function(double) clamp) {
    final raw = _prefs.get(key);
    if (raw is num) {
      final value = raw.toDouble();
      if (value.isFinite) {
        return clamp(value);
      }
    }
    return 1.0;
  }

  List<String> get enabledFeatures => List<String>.unmodifiable(
    _prefs.getStringList(keyFeaturesEnabled) ?? const [],
  );

  Future<void> setEnabledFeatures(List<String> featureIds) async {
    await _prefs.setStringList(keyFeaturesEnabled, featureIds);
  }

  bool get showCompletedTodos => _prefs.getBool(keyTodoShowCompleted) ?? false;

  Future<void> setShowCompletedTodos(bool value) async {
    await _prefs.setBool(keyTodoShowCompleted, value);
  }

  bool get updateAutoCheck => _prefs.getBool(keyUpdateAutoCheck) ?? true;

  Future<void> setUpdateAutoCheck(bool value) async {
    await _prefs.setBool(keyUpdateAutoCheck, value);
  }

  String? get updateSkippedVersion =>
      _prefs.getString(keyUpdateSkippedVersion);

  Future<void> setUpdateSkippedVersion(String? version) =>
      _setNullableString(keyUpdateSkippedVersion, version);

  String? get updateDismissedDate => _prefs.getString(keyUpdateDismissedDate);

  Future<void> setUpdateDismissedDate(String? date) =>
      _setNullableString(keyUpdateDismissedDate, date);

  bool get notificationsEnabled =>
      _prefs.getBool(keyNotificationsEnabled) ?? false;

  Future<void> setNotificationsEnabled(bool value) =>
      _prefs.setBool(keyNotificationsEnabled, value);

  bool get notifyDue => _prefs.getBool(keyNotificationsDue) ?? true;

  Future<void> setNotifyDue(bool value) =>
      _prefs.setBool(keyNotificationsDue, value);

  bool get notifyInbox => _prefs.getBool(keyNotificationsInbox) ?? true;

  Future<void> setNotifyInbox(bool value) =>
      _prefs.setBool(keyNotificationsInbox, value);

  bool get notifyAnnouncements =>
      _prefs.getBool(keyNotificationsAnnouncements) ?? true;

  Future<void> setNotifyAnnouncements(bool value) =>
      _prefs.setBool(keyNotificationsAnnouncements, value);

  /// Selected reminder lead times. An explicitly empty list means the user
  /// turned every lead off, so it does not fall back to [defaultDueLeads].
  Set<DueLead> get dueLeads {
    final names = _prefs.getStringList(keyNotificationsDueLeads);
    if (names == null) return defaultDueLeads;
    return {
      for (final lead in DueLead.values)
        if (names.contains(lead.name)) lead,
    };
  }

  Future<void> setDueLeads(Set<DueLead> leads) => _prefs.setStringList(
    keyNotificationsDueLeads,
    [for (final lead in leads) lead.name],
  );

  Future<void> _setNullableString(String key, String? value) async {
    if (value == null) {
      await _prefs.remove(key);
    } else {
      await _prefs.setString(key, value);
    }
  }

  static T _enumByName<T extends Enum>(
    List<T> values,
    String? name,
    T fallback,
  ) {
    if (name == null) return fallback;
    for (final value in values) {
      if (value.name == name) return value;
    }
    return fallback;
  }
}
