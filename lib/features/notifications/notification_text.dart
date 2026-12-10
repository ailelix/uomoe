import 'package:flutter/widgets.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/features/notifications/notification_model.dart';

/// Longest message preview shown in an inbox notification.
const int maxPreviewLength = 120;

typedef NotificationText = ({String title, String body});

/// Localized title and body for a notification of [kind] built from [c].
NotificationText notificationText(
  AppLocalizations l10n,
  NotificationKind kind,
  NotificationContent c,
) {
  switch (kind) {
    case NotificationKind.due:
      final lead = c.lead;
      final duration = lead == null ? '' : dueLeadLabel(l10n, lead);
      final course = c.courseName;
      return (
        title: c.title,
        body: course == null || course.isEmpty
            ? l10n.notificationDueBodyNoCourse(duration)
            : l10n.notificationDueBody(course, duration),
      );
    case NotificationKind.inbox:
      final preview = _truncate(c.preview ?? '');
      final course = c.courseName;
      return (
        title: c.title.isEmpty ? l10n.notificationNewMessage : c.title,
        body: course == null || course.isEmpty
            ? preview
            : l10n.notificationInboxBody(course, preview),
      );
    case NotificationKind.announcement:
      return (
        title: c.courseName ?? l10n.notificationChannelAnnouncements,
        body: c.title,
      );
    case NotificationKind.sessionExpired:
      return (
        title: l10n.notificationSessionExpiredTitle,
        body: l10n.notificationSessionExpiredBody,
      );
  }
}

/// Short label for a reminder lead time, e.g. "1 hour" / "1 小时".
String dueLeadLabel(AppLocalizations l10n, DueLead lead) => switch (lead) {
  DueLead.oneHour => l10n.dueLeadOneHour,
  DueLead.threeHours => l10n.dueLeadThreeHours,
  DueLead.oneDay => l10n.dueLeadOneDay,
  DueLead.twoDays => l10n.dueLeadTwoDays,
};

/// Localizations for notifications, which are built without a BuildContext:
/// the app's language setting, else the system language, else English.
AppLocalizations notificationL10n(LocalePref pref, Locale systemLocale) {
  final code = switch (pref) {
    LocalePref.en => 'en',
    LocalePref.zh => 'zh',
    LocalePref.system => systemLocale.languageCode == 'zh' ? 'zh' : 'en',
  };
  return lookupAppLocalizations(Locale(code));
}

String _truncate(String text) => text.length <= maxPreviewLength
    ? text
    : '${text.substring(0, maxPreviewLength)}…';
