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
  String get navBooking => 'Booking';

  @override
  String get retry => 'Retry';

  @override
  String get refresh => 'Refresh';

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

  @override
  String get cancel => 'Cancel';

  @override
  String get disclaimerAgreeCheckbox => 'I have read and agree';

  @override
  String get onboardingContinue => 'Continue';

  @override
  String get onboardingFinish => 'Finish';

  @override
  String get canvasLoginTitle => 'Sign in to Canvas';

  @override
  String get canvasLoginDescription =>
      'Sign in with your University of Manchester account to view your to-dos, courses, assignments, and messages.';

  @override
  String get canvasLoginButton => 'Sign in to Canvas';

  @override
  String get canvasLoginInProgress => 'Signing in...';

  @override
  String get canvasLoginCancelled => 'Sign-in was cancelled. Please try again.';

  @override
  String get featuresDescription =>
      'Choose any optional features you would like to enable. You can change these later in Settings.';

  @override
  String get featuresEmpty => 'No optional features are available right now.';

  @override
  String get optionalResourceBookerTitle => 'Resource Booker';

  @override
  String get optionalResourceBookerDescription =>
      'Book study rooms and teaching rooms with floor plans and live availability.';

  @override
  String get bookingNeedsLoginTitle => 'Resource Booker session expired';

  @override
  String get bookingToday => 'Today';

  @override
  String get bookingLegendFree => 'Free';

  @override
  String get bookingLegendBusy => 'Booked';

  @override
  String get bookingLegendMine => 'Mine';

  @override
  String get bookingMapReset => 'Show whole floor';

  @override
  String get bookingMyBookings => 'My bookings';

  @override
  String get bookingTypeUnavailable =>
      'This booking type is currently unavailable.';

  @override
  String get bookingOtherRooms => 'Other rooms';

  @override
  String get bookingNoResources =>
      'No bookable rooms are available for this booking type.';

  @override
  String get bookingLoadFailed => 'Load failed';

  @override
  String bookingCapacity(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String bookingRoomFreeCount(int free, int total) {
    return '$free/$total rooms free';
  }

  @override
  String get bookingLocation => 'Location';

  @override
  String get bookingFloor => 'Floor';

  @override
  String get bookingConfirmTitle => 'Confirm booking';

  @override
  String get bookingDefaultTitle => 'Study';

  @override
  String get bookingTitleLabel => 'Title';

  @override
  String get bookingTitleRequired => 'Enter a booking title';

  @override
  String get bookingInfoTitle => 'Booking notes';

  @override
  String get bookingSubmit => 'Book';

  @override
  String get bookingSlotTaken =>
      'This slot was just booked. Pick another time.';

  @override
  String get bookingGenericError =>
      'Could not create the booking. Please try again.';

  @override
  String get bookingFormLoadFailed => 'Could not load the booking form.';

  @override
  String get bookingWarningsTitle => 'Booking warnings';

  @override
  String get bookingWarningsBody =>
      'The server returned these warnings. Continue anyway?';

  @override
  String get bookingWarningsContinue => 'Continue';

  @override
  String get bookingWebFallbackTitle => 'Fill this form on the website';

  @override
  String get bookingWebFallbackBody =>
      'This booking type uses a form field the app cannot display. Open Resource Booker in your browser to complete the booking.';

  @override
  String get bookingOpenInWeb => 'Open in browser';

  @override
  String bookingFieldRequired(String field) {
    return '$field is required';
  }

  @override
  String bookingFieldRange(String field, String min, String max) {
    return '$field must be between $min and $max';
  }

  @override
  String bookingFieldInvalid(String field) {
    return '$field is invalid';
  }

  @override
  String get bookingDateLabel => 'Date';

  @override
  String get bookingTimeLabel => 'Time';

  @override
  String get bookingCapacityLabel => 'Capacity';

  @override
  String get bookingRoomLabel => 'Room';

  @override
  String get bookingNoBookings => 'No upcoming bookings';

  @override
  String get bookingCancelTitle => 'Cancel booking?';

  @override
  String get bookingCancelBody => 'This will cancel the booking.';

  @override
  String get bookingCancelReason => 'Reason (optional)';

  @override
  String get bookingCancelConfirm => 'Cancel booking';

  @override
  String get bookingKeep => 'Keep booking';

  @override
  String get bookingCancelFailed =>
      'Couldn\'t cancel the booking. Please try again.';

  @override
  String get bookingCancelled => 'Booking cancelled';

  @override
  String get settingsSectionAccount => 'Account';

  @override
  String get settingsAccountCanvas => 'Canvas';

  @override
  String get settingsAccountResourceBooker => 'Resource Booker';

  @override
  String get settingsRememberPassword => 'Remember password';

  @override
  String get settingsRememberPasswordHint =>
      'Save your Resource Booker password on this device for automatic sign-in.';

  @override
  String get settingsRememberPasswordTitle => 'Remember password';

  @override
  String get settingsRememberPasswordRisk =>
      'Your password is stored in this device\'s secure storage. Anyone with access to this device could use it to sign in to Resource Booker. Turn this off if you share the device.';

  @override
  String get settingsUsername => 'Username';

  @override
  String get settingsPassword => 'Password';

  @override
  String get settingsSignIn => 'Sign in';

  @override
  String get settingsAccountSignedIn => 'Signed in';

  @override
  String get settingsAccountSessionExpired => 'Session expired';

  @override
  String get settingsAccountSignedOut => 'Signed out';

  @override
  String get settingsRbEnable => 'Enable booking';

  @override
  String get settingsRbOff => 'Off';

  @override
  String get settingsRbSignOutHint => 'Also forgets the saved password';

  @override
  String get settingsRbSignOutConfirmTitle => 'Sign out of Resource Booker?';

  @override
  String get settingsRbSignOutConfirmBody =>
      'You will need to sign in again to book, and the saved password will be forgotten. The Booking tab stays; you can turn it off above.';

  @override
  String get settingsSignOut => 'Sign out';

  @override
  String get settingsSignOutConfirmTitle => 'Sign out of Canvas?';

  @override
  String get settingsSignOutConfirmBody =>
      'You will need to sign in again to use uomoe. Cached Canvas data on this device will be cleared.';

  @override
  String get settingsSectionFeatures => 'Optional features';

  @override
  String get settingsSectionCourses => 'Courses';

  @override
  String get settingsSectionMessages => 'Messages';

  @override
  String get settingsMessagesTimelineTitle => 'Timeline view';

  @override
  String get settingsMessagesTimelineSubtitle =>
      'Show inbox messages and announcements together in chronological order';

  @override
  String get settingsSectionAppearance => 'Appearance';

  @override
  String get settingsThemeTitle => 'Theme';

  @override
  String get settingsThemeSystem => 'Follow system';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsFontTitle => 'Font';

  @override
  String get settingsFontNotoSans => 'Noto Sans';

  @override
  String get settingsFontSystem => 'System default';

  @override
  String get settingsReduceMotionTitle => 'Reduce motion';

  @override
  String get settingsReduceMotionSubtitle =>
      'Simplify page transitions and disable button shape animations';

  @override
  String get settingsTextSizeTitle => 'Text size';

  @override
  String get settingsTextSizeSample =>
      'The quick brown fox jumps over the lazy dog. 12345';

  @override
  String get settingsUiScaleTitle => 'UI scale';

  @override
  String get settingsUiScaleSubtitle =>
      'Scales buttons, spacing, icons, and text. Applied when released.';

  @override
  String get settingsSeedColorTitle => 'Theme colour';

  @override
  String get settingsSeedColorUomPurple => 'UOM Purple';

  @override
  String get settingsSeedColorBlue => 'Blue';

  @override
  String get settingsSeedColorTeal => 'Teal';

  @override
  String get settingsSeedColorGreen => 'Green';

  @override
  String get settingsSeedColorOrange => 'Orange';

  @override
  String get settingsSeedColorRed => 'Red';

  @override
  String get settingsSeedColorPink => 'Pink';

  @override
  String get settingsSeedColorMono => 'Monochrome';

  @override
  String get settingsSeedColorDynamic => 'Follow wallpaper';

  @override
  String get settingsLanguageTitle => 'Language';

  @override
  String get settingsLanguageSystem => 'Follow system';

  @override
  String get settingsLanguageEn => 'English';

  @override
  String get settingsLanguageZh => '中文';

  @override
  String get settingsSectionStorage => 'Storage';

  @override
  String get settingsSectionAbout => 'About';

  @override
  String get settingsVersion => 'Version';

  @override
  String get settingsLicenses => 'Open-source licenses';

  @override
  String get aboutSourceCode => 'Source code';

  @override
  String get aboutDevelopers => 'Developers';

  @override
  String get aboutDescription =>
      'An unofficial, 3rd party, open source utility app for The University of Manchester.';

  @override
  String get close => 'Close';

  @override
  String get openInBrowser => 'Open in browser';

  @override
  String get openLink => 'Open link';

  @override
  String get codeBlockCopy => 'Copy code';

  @override
  String get codeBlockCopied => 'Copied to clipboard';

  @override
  String get webRefresh => 'Refresh';

  @override
  String get webOpenedInSeparateWindow => 'Opened in a separate window';

  @override
  String get errorOpenLink => 'Could not open link.';

  @override
  String get todoShowCompleted => 'Show completed';

  @override
  String get todoEmpty => 'Nothing due';

  @override
  String get todoGroupOverdue => 'Overdue';

  @override
  String get todoGroupToday => 'Today';

  @override
  String get todoGroupTomorrow => 'Tomorrow';

  @override
  String get todoGroupThisWeek => 'This week';

  @override
  String get todoGroupLater => 'Later';

  @override
  String todoGroupWithCount(String group, int count) {
    return '$group · $count';
  }

  @override
  String get todoMarkedComplete => 'Completed';

  @override
  String get todoMarkedIncomplete => 'Marked incomplete';

  @override
  String get todoUndo => 'Undo';

  @override
  String get coursesLayoutList => 'List';

  @override
  String get coursesLayoutCard => 'Cards';

  @override
  String get coursesEmpty => 'No courses found';

  @override
  String get coursesAllHidden =>
      'All courses are hidden. Choose which courses to show in Manage Courses.';

  @override
  String get manageCoursesRestoreDefaults => 'Restore defaults';

  @override
  String get manageCoursesRestoreConfirmTitle => 'Restore default courses?';

  @override
  String get manageCoursesRestoreConfirmBody =>
      'This will clear your custom course visibility and order and follow your Canvas favourites again.';

  @override
  String get manageCoursesDragHint => 'Drag to reorder';

  @override
  String get courseTabsEmpty => 'No course sections available';

  @override
  String get courseTabExternalHint => 'This section opens in a web view.';

  @override
  String get modulesEmpty => 'No modules yet';

  @override
  String modulesUnlocksAt(String date) {
    return 'Unlocks $date';
  }

  @override
  String modulesRequires(String modules) {
    return 'Requires: $modules';
  }

  @override
  String get modulesItemCompleted => 'Completed';

  @override
  String get modulesItemRequired => 'Required';

  @override
  String get modulesItemMustView => 'View';

  @override
  String get modulesItemMustSubmit => 'Submit';

  @override
  String get modulesItemMustContribute => 'Contribute';

  @override
  String modulesItemMinScore(String score) {
    return 'Score at least $score';
  }

  @override
  String get modulesItemMustMarkDone => 'Mark as done';

  @override
  String get modulesItemLockedSequence => 'Complete previous items first';

  @override
  String get modulesItemLocked => 'Locked';

  @override
  String modulesItemPoints(String points) {
    return '$points pts';
  }

  @override
  String modulesItemDue(String date) {
    return 'Due $date';
  }

  @override
  String get modulesSequencePrevious => 'Previous';

  @override
  String get modulesSequenceNext => 'Next';

  @override
  String get pagesEmpty => 'No pages yet';

  @override
  String get pagesFrontPageBadge => 'Front page';

  @override
  String get pageFrontPageEmpty => 'This course does not have a front page.';

  @override
  String get pageEmptyBody => 'This page has no content.';

  @override
  String pageUpdatedAt(String date) {
    return 'Updated $date';
  }

  @override
  String get syllabusEmpty => 'No syllabus available';

  @override
  String get announcementsEmpty => 'No announcements yet';

  @override
  String get announcementEmptyBody => 'This announcement has no content.';

  @override
  String get assignmentStatusNotSubmitted => 'Not submitted';

  @override
  String get assignmentStatusSubmitted => 'Submitted';

  @override
  String get assignmentStatusLate => 'Late';

  @override
  String get assignmentStatusMissing => 'Missing';

  @override
  String get assignmentStatusGraded => 'Graded';

  @override
  String get assignmentStatusExcused => 'Excused';

  @override
  String get assignmentsEmpty => 'No assignments yet';

  @override
  String get assignmentsGroupUpcoming => 'Upcoming';

  @override
  String get assignmentsGroupPast => 'Past';

  @override
  String get assignmentsGroupNoDueDate => 'No due date';

  @override
  String assignmentDueAt(String date) {
    return 'Due $date';
  }

  @override
  String get assignmentNoDueDate => 'No due date';

  @override
  String assignmentPoints(String points) {
    return '$points pts';
  }

  @override
  String get assignmentNotGraded => 'Not graded';

  @override
  String get assignmentGradeCardTitle => 'Grade';

  @override
  String assignmentScoreOutOf(String score, String possible) {
    return '$score / $possible';
  }

  @override
  String get assignmentLatestComment => 'Latest comment';

  @override
  String get assignmentViewSubmissions => 'View submissions';

  @override
  String get assignmentNoDescription => 'No description provided.';

  @override
  String get assignmentSubmitAction => 'Submit assignment';

  @override
  String get assignmentOpenQuizAction => 'Open quiz';

  @override
  String get assignmentOpenToolAction => 'Open tool';

  @override
  String get assignmentNoOnlineSubmission => 'No online submission';

  @override
  String get submissionsEmpty => 'No submissions yet';

  @override
  String get submissionsAttemptsSection => 'Attempts';

  @override
  String get submissionsCommentsSection => 'Comments';

  @override
  String get submissionsCommentsEmpty => 'No comments yet';

  @override
  String submissionAttemptNumber(int number) {
    return 'Attempt $number';
  }

  @override
  String get submissionAttemptUnnumbered => 'Submission';

  @override
  String submissionSubmittedAt(String date) {
    return 'Submitted $date';
  }

  @override
  String get submissionNotSubmitted => 'Not submitted';

  @override
  String get submissionPendingGrade => 'Not yet graded';

  @override
  String get submissionCommentUnknownAuthor => 'Unknown';

  @override
  String get submitMethodLabel => 'Submission method';

  @override
  String get submitTypeUpload => 'File upload';

  @override
  String get submitTypeText => 'Text entry';

  @override
  String get submitTypeUrl => 'Website URL';

  @override
  String get submitTypeOpenTool => 'External tool';

  @override
  String get submitPickFiles => 'Choose files';

  @override
  String get submitAddMoreFiles => 'Add more files';

  @override
  String get submitNoFilesSelected => 'No files selected';

  @override
  String submitAllowedExtensions(String extensions) {
    return 'Allowed file types: $extensions';
  }

  @override
  String get submitRemoveFile => 'Remove file';

  @override
  String get submitFileWaiting => 'Waiting...';

  @override
  String get submitFileUploading => 'Uploading...';

  @override
  String get submitFileUploaded => 'Uploaded';

  @override
  String get submitTextLabel => 'Your response';

  @override
  String get submitTextHint => 'Write your submission here...';

  @override
  String get submitTextRequired => 'Please enter some text before submitting.';

  @override
  String get submitUrlLabel => 'Website URL';

  @override
  String get submitUrlHint => 'https://example.com';

  @override
  String get submitUrlInvalid => 'Enter a valid http:// or https:// URL.';

  @override
  String get submitButton => 'Submit';

  @override
  String get submitSubmitting => 'Submitting...';

  @override
  String get submitSuccess => 'Assignment submitted';

  @override
  String get submitFileReadError => 'Could not read the selected file.';

  @override
  String get discussionsEmpty => 'No discussions yet';

  @override
  String get discussionNewAction => 'New discussion';

  @override
  String get discussionLoadMore => 'Load more';

  @override
  String get discussionPinned => 'Pinned';

  @override
  String get discussionLocked => 'Locked';

  @override
  String discussionRepliesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count replies',
      one: '1 reply',
      zero: 'No replies',
    );
    return '$_temp0';
  }

  @override
  String discussionUnreadCount(int count) {
    return '$count unread';
  }

  @override
  String discussionLastReplyAt(String date) {
    return 'Last reply $date';
  }

  @override
  String get discussionEmptyBody => 'No content.';

  @override
  String get discussionRepliesHeader => 'Replies';

  @override
  String get discussionRepliesEmpty => 'No replies yet';

  @override
  String get discussionDeletedReply => 'Deleted reply';

  @override
  String discussionReplyingTo(String name) {
    return 'Replying to $name';
  }

  @override
  String get discussionUnknownAuthor => 'Unknown';

  @override
  String get discussionReplyAction => 'Reply';

  @override
  String get discussionReplyToTopicAction => 'Reply to topic';

  @override
  String get discussionReplyHint => 'Write a reply...';

  @override
  String get discussionReplySend => 'Send';

  @override
  String get discussionReplyPosted => 'Reply posted';

  @override
  String get discussionReplyEmptyError => 'Please enter a reply.';

  @override
  String get discussionLockedBanner => 'This discussion is locked for replies.';

  @override
  String get discussionAnonymousNotice =>
      'Canvas hides replies to anonymous discussions from apps. Open this discussion in Canvas to read and reply.';

  @override
  String get discussionOpenInCanvas => 'Open in Canvas';

  @override
  String get discussionUnavailableBody =>
      'This discussion couldn\'t be loaded in the app. Open it in Canvas to continue.';

  @override
  String get discussionNewTitleLabel => 'Title';

  @override
  String get discussionNewTitleHint => 'Enter a discussion title';

  @override
  String get discussionNewTitleRequired => 'Please enter a title.';

  @override
  String get discussionNewBodyLabel => 'Message';

  @override
  String get discussionNewBodyHint => 'Write your discussion post...';

  @override
  String get discussionPostAction => 'Post';

  @override
  String get discussionPosting => 'Posting...';

  @override
  String get discussionCreated => 'Discussion created';

  @override
  String get gradesCurrentTotal => 'Current grade';

  @override
  String get gradesHiddenByTeacher => 'Hidden by teacher';

  @override
  String get gradesNotAvailable => 'No grade yet';

  @override
  String get gradesStatusNotGraded => 'Not graded';

  @override
  String get filesUnavailableForCourse =>
      'Files are not available for this course';

  @override
  String get filesFolderEmpty => 'This folder is empty';

  @override
  String filesFolderSubfoldersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders',
      one: '1 folder',
    );
    return '$_temp0';
  }

  @override
  String filesFolderFilesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String filesFolderFallbackName(int id) {
    return 'Folder #$id';
  }

  @override
  String get filesDownloadedTooltip => 'Downloaded';

  @override
  String get filesNotDownloadedTooltip => 'Not downloaded';

  @override
  String get filesLoadMore => 'Load more';

  @override
  String get filesDeleteLocalCopy => 'Delete local copy';

  @override
  String get filesDeleteLocalConfirmTitle => 'Delete local copy?';

  @override
  String filesDeleteLocalConfirmBody(String name) {
    return 'Remove the downloaded copy of \"$name\" from this device? You can download it again later.';
  }

  @override
  String get filesDeleteAction => 'Delete';

  @override
  String get filesDeletedLocalCopy => 'Deleted local copy';

  @override
  String get filePreviewOpenWith => 'Open with…';

  @override
  String get filePreviewDownloading => 'Downloading file…';

  @override
  String get filePreviewLoadingPreview => 'Loading preview…';

  @override
  String get filePreviewOpenedExternallyTitle => 'Opened in external app';

  @override
  String get filePreviewOpenedExternallyBody =>
      'This file was downloaded and opened with another app on your device.';

  @override
  String get filePreviewOpenedInWebTitle => 'Opened in web preview';

  @override
  String get filePreviewOpenedInWebBody =>
      'This document opened in Canvas DocViewer.';

  @override
  String get filePreviewOpenAgain => 'Open again';

  @override
  String get filePreviewOpenOnCanvas => 'Open on Canvas';

  @override
  String get filePreviewMetadataUnavailable =>
      'File details are unavailable directly from this link. Opening on Canvas instead.';

  @override
  String get filePreviewCouldNotOpenExternally =>
      'No app could open this file.';

  @override
  String get filePreviewPdfError => 'Could not render this PDF file.';

  @override
  String get filePreviewImageError => 'Could not load this image.';

  @override
  String get downloadsEmpty => 'No downloaded files';

  @override
  String downloadsTotalSize(String size) {
    return 'Total storage used: $size';
  }

  @override
  String downloadsFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String get downloadsDeleteAll => 'Delete all';

  @override
  String get downloadsDeleteAllConfirmTitle => 'Delete all downloaded files?';

  @override
  String downloadsDeleteAllConfirmBody(int count, String size) {
    return 'This will remove all $count downloaded files ($size) from this device.';
  }

  @override
  String get downloadsDeletedAll => 'Deleted all downloaded files';

  @override
  String get fileShowInFolder => 'Show in folder';

  @override
  String get fileShowInFolderFailed => 'Couldn\'t open the file\'s folder.';

  @override
  String get filePreviewUnsupportedTitle => 'No in-app preview';

  @override
  String get filePreviewUnsupportedBody =>
      'This file type can\'t be shown in the app. Use the button at the top right to open or share it.';

  @override
  String get fileShare => 'Share';

  @override
  String get fileOpenWithDefaultApp => 'Open with default app';

  @override
  String get fileShareFailed => 'Couldn\'t open or share this file.';

  @override
  String get downloadsVideos => 'Videos';

  @override
  String get messagesSegmentInbox => 'Inbox';

  @override
  String get messagesSegmentAnnouncements => 'Announcements';

  @override
  String get messagesFilterInbox => 'Inbox';

  @override
  String get messagesFilterUnread => 'Unread';

  @override
  String get messagesFilterSent => 'Sent';

  @override
  String get messagesFilterLabel => 'Filter';

  @override
  String get messagesNewAction => 'New message';

  @override
  String get messagesInboxEmpty => 'No messages';

  @override
  String get messagesUnreadEmpty => 'No unread messages';

  @override
  String get messagesSentEmpty => 'No sent messages';

  @override
  String get messagesTimelineEmpty => 'No messages or recent announcements';

  @override
  String get messagesAnnouncementsEmpty =>
      'No announcements in the last 30 days';

  @override
  String get messagesLoadMore => 'Load more';

  @override
  String get messagesNoSubject => '(No subject)';

  @override
  String get messagesUnknownAuthor => 'Unknown';

  @override
  String get messagesSelectPrompt => 'Select a conversation or announcement';

  @override
  String get messagesConversationEmpty => 'No messages in this conversation';

  @override
  String get messagesAttachmentsLabel => 'Attachments';

  @override
  String get messagesAttachFiles => 'Attach files';

  @override
  String get messagesRemoveAttachment => 'Remove attachment';

  @override
  String get messagesReplyHint => 'Write a reply…';

  @override
  String get messagesReplySend => 'Send';

  @override
  String get messagesReplySent => 'Reply sent';

  @override
  String get messagesComposeCourseLabel => 'Course';

  @override
  String get messagesComposeCourseHint => 'Select a course';

  @override
  String get messagesComposeNoCourses =>
      'No visible courses available to message.';

  @override
  String get messagesComposeRecipientsLabel => 'Recipients';

  @override
  String get messagesComposeRecipientSearchHint =>
      'Search people in this course…';

  @override
  String get messagesComposeSelectCourseFirst =>
      'Select a course first to search recipients.';

  @override
  String get messagesComposeNoRecipientsFound => 'No matching recipients found';

  @override
  String get messagesComposeSubjectLabel => 'Subject';

  @override
  String get messagesComposeSubjectHint => 'Subject (optional)';

  @override
  String get messagesComposeBodyLabel => 'Message';

  @override
  String get messagesComposeBodyHint => 'Write your message…';

  @override
  String get messagesComposeSend => 'Send';

  @override
  String get messagesComposeSending => 'Sending…';

  @override
  String get messagesComposeSent => 'Message sent';

  @override
  String get messagesFileReadError => 'Could not read the selected file.';

  @override
  String get lectureRecording => 'Lecture recording';

  @override
  String get studioVideo => 'Canvas Studio video';

  @override
  String get canvasVideo => 'Canvas video';

  @override
  String get videoOpenInBrowser => 'Open in browser';

  @override
  String get videoRetry => 'Retry';

  @override
  String get videoLoadFailed => 'Couldn\'t load this recording';

  @override
  String get videoCaptions => 'Captions';

  @override
  String get videoSpeed => 'Speed';

  @override
  String get videoFullscreen => 'Full screen';

  @override
  String get videoExitFullscreen => 'Exit full screen';

  @override
  String get videoDownload => 'Download';

  @override
  String get videoCancelDownload => 'Cancel download';

  @override
  String get videoDownloaded => 'Downloaded';

  @override
  String get videoDownloadFailed => 'Download failed';

  @override
  String updateDialogTitle(String version) {
    return 'New version $version available';
  }

  @override
  String updateDialogCurrentVersion(String version) {
    return 'Current version $version';
  }

  @override
  String get updateDialogNoNotes =>
      'No release notes provided for this version.';

  @override
  String get updateDialogAllReleases => 'View all release notes';

  @override
  String get updateSkipVersion => 'Skip this version';

  @override
  String get updateClose => 'Close';

  @override
  String get updateInstall => 'Update';

  @override
  String get updateOpenDownloadPage => 'Go to download';

  @override
  String updateDownloading(String received, String total) {
    return 'Downloading $received / $total';
  }

  @override
  String get updateVerifying => 'Verifying checksum…';

  @override
  String get updateNeedsPermission =>
      'Allow installing unknown apps in system settings to continue.';

  @override
  String get updateOpenSettings => 'Open settings';

  @override
  String get updateInstalling => 'Starting installer…';

  @override
  String get updateInstallerLaunched =>
      'System installer opened. If you cancelled it, you can open it again.';

  @override
  String get updateReinstall => 'Install again';

  @override
  String get updateCancel => 'Cancel';

  @override
  String get updateRetry => 'Retry';

  @override
  String get updateFailedNoAsset => 'No compatible APK found for this device.';

  @override
  String get updateFailedNetwork => 'Download failed due to a network error.';

  @override
  String get updateFailedChecksum => 'Could not verify the APK checksum.';

  @override
  String get updateFailedInstall => 'Could not start the system installer.';

  @override
  String get updateUpToDate => 'You are up to date';

  @override
  String get updateCheckFailed => 'Couldn\'t check for updates';

  @override
  String get settingsAutoCheckUpdates => 'Check for updates automatically';

  @override
  String get aboutCheckForUpdates => 'Check for updates';

  @override
  String get aboutReleaseNotes => 'Release notes';

  @override
  String get aboutReleaseNotesUnavailable => 'Unable to load release notes';

  @override
  String notificationDueBody(String course, String duration) {
    return '$course · due in $duration';
  }

  @override
  String notificationDueBodyNoCourse(String duration) {
    return 'Due in $duration';
  }

  @override
  String notificationInboxBody(String course, String preview) {
    return '$course: $preview';
  }

  @override
  String get notificationNewMessage => 'New message';

  @override
  String get notificationSessionExpiredTitle => 'Canvas sign-in expired';

  @override
  String get notificationSessionExpiredBody => 'Open uomoe to sign in again';

  @override
  String get notificationChannelDue => 'Due reminders';

  @override
  String get notificationChannelInbox => 'Inbox';

  @override
  String get notificationChannelAnnouncements => 'Announcements';

  @override
  String get notificationChannelAccount => 'Account';

  @override
  String get dueLeadOneHour => '1 hour';

  @override
  String get dueLeadThreeHours => '3 hours';

  @override
  String get dueLeadOneDay => '1 day';

  @override
  String get dueLeadTwoDays => '2 days';

  @override
  String get settingsSectionNotifications => 'Notifications';

  @override
  String get settingsNotificationsTitle => 'Notifications';

  @override
  String get settingsNotifyDueTitle => 'Due date reminders';

  @override
  String get settingsDueLeadsTitle => 'Remind me before';

  @override
  String get settingsDueLeadsOff => 'Off';

  @override
  String get settingsDueLeadsSeparator => ', ';

  @override
  String get settingsDueLeadsSave => 'Save';

  @override
  String get settingsNotifyInboxTitle => 'New messages';

  @override
  String get settingsNotifyAnnouncementsTitle => 'New announcements';

  @override
  String get settingsNotificationsDesktopHint =>
      'Notifications only arrive while uomoe is running';

  @override
  String get settingsNotificationsPermissionDenied =>
      'Notification permission denied. Enable it in system settings.';
}
