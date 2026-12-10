import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/app_settings.dart';
import 'package:uomoe/features/notifications/notification_model.dart';
import 'package:uomoe/features/notifications/notification_text.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final zh = lookupAppLocalizations(const Locale('zh'));

  const due = NotificationContent(
    title: 'Coursework 1',
    courseName: 'COMP101',
    lead: DueLead.oneHour,
  );
  const inbox = NotificationContent(
    title: 'Lab question',
    courseName: 'COMP101',
    preview: 'See you at 3pm',
  );
  const announcement = NotificationContent(
    title: 'Room change',
    courseName: 'COMP101',
  );

  test('en texts', () {
    expect(notificationText(en, NotificationKind.due, due), (
      title: 'Coursework 1',
      body: 'COMP101 · due in 1 hour',
    ));
    expect(notificationText(en, NotificationKind.inbox, inbox), (
      title: 'Lab question',
      body: 'COMP101: See you at 3pm',
    ));
    expect(notificationText(en, NotificationKind.announcement, announcement), (
      title: 'COMP101',
      body: 'Room change',
    ));
    expect(
      notificationText(
        en,
        NotificationKind.sessionExpired,
        const NotificationContent(title: ''),
      ),
      (title: 'Canvas sign-in expired', body: 'Open uomoe to sign in again'),
    );
    expect(en.notificationNewMessage, 'New message');
  });

  test('zh texts', () {
    expect(notificationText(zh, NotificationKind.due, due), (
      title: 'Coursework 1',
      body: 'COMP101 · 1 小时后截止',
    ));
    expect(notificationText(zh, NotificationKind.inbox, inbox), (
      title: 'Lab question',
      body: 'COMP101：See you at 3pm',
    ));
    expect(
      notificationText(
        zh,
        NotificationKind.sessionExpired,
        const NotificationContent(title: ''),
      ),
      (title: 'Canvas 登录已过期', body: '打开 uomoe 重新登录'),
    );
  });

  test('lead labels', () {
    expect(DueLead.values.map((l) => dueLeadLabel(en, l)), [
      '1 hour',
      '3 hours',
      '1 day',
      '2 days',
    ]);
    expect(DueLead.values.map((l) => dueLeadLabel(zh, l)), [
      '1 小时',
      '3 小时',
      '1 天',
      '2 天',
    ]);
  });

  test('empty subject falls back and long previews are truncated', () {
    final text = notificationText(
      en,
      NotificationKind.inbox,
      NotificationContent(title: '', preview: 'x' * 200),
    );
    expect(text.title, 'New message');
    expect(text.body, '${'x' * 120}…');
  });

  test('missing course drops the prefix', () {
    final text = notificationText(
      en,
      NotificationKind.due,
      const NotificationContent(title: 'Essay', lead: DueLead.twoDays),
    );
    expect(text.body, 'Due in 2 days');
  });

  test('notificationL10n follows settings then system locale', () {
    expect(
      notificationL10n(LocalePref.zh, const Locale('en')).localeName,
      'zh',
    );
    expect(
      notificationL10n(LocalePref.system, const Locale('zh', 'CN')).localeName,
      'zh',
    );
    expect(
      notificationL10n(LocalePref.system, const Locale('fr')).localeName,
      'en',
    );
  });
}
