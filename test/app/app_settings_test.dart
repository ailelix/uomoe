import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/features/notifications/notification_model.dart';

void main() {
  group('AppSettings', () {
    test('notification settings default and round-trip', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      expect(settings.notificationsEnabled, isFalse);
      expect(
        [settings.notifyDue, settings.notifyInbox, settings.notifyAnnouncements],
        [true, true, true],
      );
      expect(settings.dueLeads, {DueLead.oneDay, DueLead.oneHour});

      await settings.setNotificationsEnabled(true);
      await settings.setNotifyDue(false);
      await settings.setNotifyInbox(false);
      await settings.setNotifyAnnouncements(false);
      await settings.setDueLeads({DueLead.threeHours});

      final reloaded = AppSettings(prefs);
      expect(reloaded.notificationsEnabled, isTrue);
      expect(
        [reloaded.notifyDue, reloaded.notifyInbox, reloaded.notifyAnnouncements],
        [false, false, false],
      );
      expect(reloaded.dueLeads, {DueLead.threeHours});
    });

    test('unknown lead names are ignored', () async {
      SharedPreferences.setMockInitialValues({
        AppSettings.keyNotificationsDueLeads: ['oneDay', 'bogus'],
      });
      final prefs = await SharedPreferences.getInstance();
      expect(AppSettings(prefs).dueLeads, {DueLead.oneDay});
    });

    test('empty lead list means no reminders', () async {
      SharedPreferences.setMockInitialValues({
        AppSettings.keyNotificationsDueLeads: <String>[],
      });
      final prefs = await SharedPreferences.getInstance();
      expect(AppSettings(prefs).dueLeads, isEmpty);
    });

    test('due lead durations', () {
      expect(DueLead.oneHour.duration, const Duration(hours: 1));
      expect(DueLead.threeHours.duration, const Duration(hours: 3));
      expect(DueLead.oneDay.duration, const Duration(days: 1));
      expect(DueLead.twoDays.duration, const Duration(days: 2));
    });

    test('returns expected defaults when preferences are empty', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      expect(settings.acceptedDisclaimerVersion, isNull);
      expect(settings.onboardingCompleted, isFalse);
      expect(settings.courseLayout, CourseLayout.list);
      expect(settings.courseOverrides, isEmpty);
      expect(settings.messagesTimeline, isFalse);
      expect(settings.theme, ThemePref.system);
      expect(settings.locale, LocalePref.system);
      expect(settings.font, FontPref.notoSans);
      expect(settings.textScale, 1.0);
      expect(settings.uiScale, 1.0);
      expect(settings.seedColor, SeedColorPref.uomPurple);
      expect(settings.reduceMotion, isFalse);
      expect(settings.enabledFeatures, isEmpty);
      expect(settings.showCompletedTodos, isFalse);
      expect(settings.updateAutoCheck, isTrue);
      expect(settings.updateSkippedVersion, isNull);
      expect(settings.updateDismissedDate, isNull);
    });

    test('round-trips every settings key', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      await settings.setAcceptedDisclaimerVersion(1);
      await settings.setOnboardingCompleted(true);
      await settings.setCourseLayout(CourseLayout.card);
      await settings.setCourseOverrides(const [
        CourseOverride(courseId: 101, visible: true, order: 0),
        CourseOverride(courseId: 202, visible: false, order: 1),
      ]);
      await settings.setMessagesTimeline(true);
      await settings.setTheme(ThemePref.dark);
      await settings.setLocale(LocalePref.zh);
      await settings.setFont(FontPref.system);
      await settings.setTextScale(1.25);
      await settings.setUiScale(0.85);
      await settings.setSeedColor(SeedColorPref.blue);
      await settings.setReduceMotion(true);
      await settings.setEnabledFeatures(const ['resource_booker']);
      await settings.setShowCompletedTodos(true);
      await settings.setUpdateAutoCheck(false);
      await settings.setUpdateSkippedVersion('1.2.0');
      await settings.setUpdateDismissedDate('2026-12-09');

      // Re-read via a fresh AppSettings instance over the same prefs.
      final reloaded = AppSettings(prefs);
      expect(reloaded.acceptedDisclaimerVersion, 1);
      expect(reloaded.onboardingCompleted, isTrue);
      expect(reloaded.courseLayout, CourseLayout.card);
      expect(reloaded.courseOverrides, const [
        CourseOverride(courseId: 101, visible: true, order: 0),
        CourseOverride(courseId: 202, visible: false, order: 1),
      ]);
      expect(reloaded.messagesTimeline, isTrue);
      expect(reloaded.theme, ThemePref.dark);
      expect(reloaded.locale, LocalePref.zh);
      expect(reloaded.font, FontPref.system);
      expect(reloaded.textScale, 1.25);
      expect(reloaded.uiScale, 0.85);
      expect(reloaded.seedColor, SeedColorPref.blue);
      expect(reloaded.reduceMotion, isTrue);
      expect(reloaded.enabledFeatures, const ['resource_booker']);
      expect(reloaded.showCompletedTodos, isTrue);
      expect(reloaded.updateAutoCheck, isFalse);
      expect(reloaded.updateSkippedVersion, '1.2.0');
      expect(reloaded.updateDismissedDate, '2026-12-09');

      // Verify exact spec §8 SharedPreferences key names.
      expect(prefs.getInt('disclaimer.acceptedVersion'), 1);
      expect(prefs.getBool('onboarding.completed'), isTrue);
      expect(prefs.getString('courses.layout'), 'card');
      expect(prefs.getString('courses.overrides'), isNotNull);
      expect(prefs.getBool('messages.timeline'), isTrue);
      expect(prefs.getString('appearance.theme'), 'dark');
      expect(prefs.getString('appearance.locale'), 'zh');
      expect(prefs.getString('appearance.font'), 'system');
      expect(prefs.getDouble('appearance.textScale'), 1.25);
      expect(prefs.getDouble('appearance.uiScale'), 0.85);
      expect(prefs.getString('appearance.seedColor'), 'blue');
      expect(prefs.getBool('appearance.reduceMotion'), isTrue);
      expect(prefs.getStringList('features.enabled'), const ['resource_booker']);
      expect(prefs.getBool('todo.showCompleted'), isTrue);
      expect(prefs.getBool('update.autoCheck'), isFalse);
      expect(prefs.getString('update.skippedVersion'), '1.2.0');
      expect(prefs.getString('update.dismissedDate'), '2026-12-09');
    });

    test('falls back safely on invalid stored enum or overrides JSON', () async {
      SharedPreferences.setMockInitialValues({
        'courses.layout': 'invalid',
        'courses.overrides': 'not-valid-json',
        'appearance.theme': 'neon',
        'appearance.locale': 'fr',
        'appearance.font': 'papyrus',
        'appearance.textScale': 'big',
        'appearance.uiScale': 'tiny',
        'appearance.seedColor': 'gold',
      });
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      expect(settings.courseLayout, CourseLayout.list);
      expect(settings.courseOverrides, isEmpty);
      expect(settings.theme, ThemePref.system);
      expect(settings.locale, LocalePref.system);
      expect(settings.font, FontPref.notoSans);
      expect(settings.textScale, 1.0);
      expect(settings.uiScale, 1.0);
      expect(settings.seedColor, SeedColorPref.uomPurple);
    });

    test('clears acceptedDisclaimerVersion when set to null', () async {
      SharedPreferences.setMockInitialValues({'disclaimer.acceptedVersion': 1});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      await settings.setAcceptedDisclaimerVersion(null);
      expect(settings.acceptedDisclaimerVersion, isNull);
    });

    test('setting update strings to null removes them', () async {
      SharedPreferences.setMockInitialValues({
        'update.skippedVersion': '1.2.0',
        'update.dismissedDate': '2026-12-09',
      });
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings(prefs);

      await settings.setUpdateSkippedVersion(null);
      await settings.setUpdateDismissedDate(null);

      expect(settings.updateSkippedVersion, isNull);
      expect(settings.updateDismissedDate, isNull);
      expect(prefs.containsKey('update.skippedVersion'), isFalse);
      expect(prefs.containsKey('update.dismissedDate'), isFalse);
    });
  });
}
