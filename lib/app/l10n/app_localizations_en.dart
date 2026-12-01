// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'uomoe';

  @override
  String get navTodo => 'Todo';

  @override
  String get navCourses => 'Courses';

  @override
  String get navMessages => 'Messages';

  @override
  String get navSettings => 'Settings';

  @override
  String get retry => 'Retry';

  @override
  String get needsLoginBannerTitle => 'Canvas session expired';

  @override
  String get needsLoginBannerAction => 'Sign in again';

  @override
  String get errorNeedsLogin =>
      'Your session has expired. Please sign in again.';

  @override
  String get errorOffline =>
      'No internet connection. Check your network and try again.';

  @override
  String errorServerRejected(int statusCode) {
    return 'The server rejected this request ($statusCode).';
  }

  @override
  String get errorServiceFailure =>
      'The service is temporarily unavailable. Please try again later.';

  @override
  String get errorUnknown => 'Something went wrong. Please try again.';

  @override
  String get offlineLabel => 'Offline';

  @override
  String offlineUpdatedAt(String timeAgo) {
    return 'Offline · Updated $timeAgo';
  }

  @override
  String get relativeTimeJustNow => 'just now';

  @override
  String relativeTimeMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes ago',
      one: '1 minute ago',
    );
    return '$_temp0';
  }

  @override
  String relativeTimeHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours ago',
      one: '1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String relativeTimeDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get placeholderComingSoon => 'Coming soon';

  @override
  String get routeDisclaimer => 'Disclaimer';

  @override
  String get routeCanvasLogin => 'Sign in to Canvas';

  @override
  String get routeFeatures => 'Optional Features';

  @override
  String get routeCourseDetail => 'Course';

  @override
  String get routeModules => 'Modules';

  @override
  String get routeAssignments => 'Assignments';

  @override
  String get routeAssignmentDetail => 'Assignment';

  @override
  String get routeSubmissions => 'Submissions';

  @override
  String get routeSubmitAssignment => 'Submit Assignment';

  @override
  String get routeDiscussions => 'Discussions';

  @override
  String get routeDiscussionDetail => 'Discussion';

  @override
  String get routeAnnouncements => 'Announcements';

  @override
  String get routeAnnouncementDetail => 'Announcement';

  @override
  String get routePages => 'Pages';

  @override
  String get routePageDetail => 'Page';

  @override
  String get routeFiles => 'Files';

  @override
  String get routeGrades => 'Grades';

  @override
  String get routeSyllabus => 'Syllabus';

  @override
  String get routeCourseTab => 'Course Tab';

  @override
  String get routeConversation => 'Conversation';

  @override
  String get routeComposeMessage => 'New Message';

  @override
  String get routeManageCourses => 'Manage Courses';

  @override
  String get routeDownloads => 'Downloaded Files';

  @override
  String get routeAbout => 'About';

  @override
  String get routeFilePreview => 'File Preview';

  @override
  String get routeWeb => 'Web';
}
