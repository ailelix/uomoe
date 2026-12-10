// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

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
    Locale('zh'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'uomoe'**
  String get appTitle;

  /// No description provided for @navTodo.
  ///
  /// In en, this message translates to:
  /// **'Todo'**
  String get navTodo;

  /// No description provided for @navCourses.
  ///
  /// In en, this message translates to:
  /// **'Courses'**
  String get navCourses;

  /// No description provided for @navMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get navMessages;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @navBooking.
  ///
  /// In en, this message translates to:
  /// **'Booking'**
  String get navBooking;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @needsLoginBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Canvas session expired'**
  String get needsLoginBannerTitle;

  /// No description provided for @needsLoginBannerAction.
  ///
  /// In en, this message translates to:
  /// **'Sign in again'**
  String get needsLoginBannerAction;

  /// No description provided for @errorNeedsLogin.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please sign in again.'**
  String get errorNeedsLogin;

  /// No description provided for @errorOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Check your network and try again.'**
  String get errorOffline;

  /// No description provided for @errorServerRejected.
  ///
  /// In en, this message translates to:
  /// **'The server rejected this request ({statusCode}).'**
  String errorServerRejected(int statusCode);

  /// No description provided for @errorServiceFailure.
  ///
  /// In en, this message translates to:
  /// **'The service is temporarily unavailable. Please try again later.'**
  String get errorServiceFailure;

  /// No description provided for @errorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorUnknown;

  /// No description provided for @offlineLabel.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offlineLabel;

  /// No description provided for @offlineUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Offline · Updated {timeAgo}'**
  String offlineUpdatedAt(String timeAgo);

  /// No description provided for @relativeTimeJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get relativeTimeJustNow;

  /// No description provided for @relativeTimeMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute ago} other{{count} minutes ago}}'**
  String relativeTimeMinutesAgo(int count);

  /// No description provided for @relativeTimeHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour ago} other{{count} hours ago}}'**
  String relativeTimeHoursAgo(int count);

  /// No description provided for @relativeTimeDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day ago} other{{count} days ago}}'**
  String relativeTimeDaysAgo(int count);

  /// No description provided for @placeholderComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get placeholderComingSoon;

  /// No description provided for @routeDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Disclaimer'**
  String get routeDisclaimer;

  /// No description provided for @routeCanvasLogin.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Canvas'**
  String get routeCanvasLogin;

  /// No description provided for @routeFeatures.
  ///
  /// In en, this message translates to:
  /// **'Optional Features'**
  String get routeFeatures;

  /// No description provided for @routeCourseDetail.
  ///
  /// In en, this message translates to:
  /// **'Course'**
  String get routeCourseDetail;

  /// No description provided for @routeModules.
  ///
  /// In en, this message translates to:
  /// **'Modules'**
  String get routeModules;

  /// No description provided for @routeAssignments.
  ///
  /// In en, this message translates to:
  /// **'Assignments'**
  String get routeAssignments;

  /// No description provided for @routeAssignmentDetail.
  ///
  /// In en, this message translates to:
  /// **'Assignment'**
  String get routeAssignmentDetail;

  /// No description provided for @routeSubmissions.
  ///
  /// In en, this message translates to:
  /// **'Submissions'**
  String get routeSubmissions;

  /// No description provided for @routeSubmitAssignment.
  ///
  /// In en, this message translates to:
  /// **'Submit Assignment'**
  String get routeSubmitAssignment;

  /// No description provided for @routeDiscussions.
  ///
  /// In en, this message translates to:
  /// **'Discussions'**
  String get routeDiscussions;

  /// No description provided for @routeDiscussionDetail.
  ///
  /// In en, this message translates to:
  /// **'Discussion'**
  String get routeDiscussionDetail;

  /// No description provided for @routeAnnouncements.
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get routeAnnouncements;

  /// No description provided for @routeAnnouncementDetail.
  ///
  /// In en, this message translates to:
  /// **'Announcement'**
  String get routeAnnouncementDetail;

  /// No description provided for @routePages.
  ///
  /// In en, this message translates to:
  /// **'Pages'**
  String get routePages;

  /// No description provided for @routePageDetail.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get routePageDetail;

  /// No description provided for @routeFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get routeFiles;

  /// No description provided for @routeGrades.
  ///
  /// In en, this message translates to:
  /// **'Grades'**
  String get routeGrades;

  /// No description provided for @routeSyllabus.
  ///
  /// In en, this message translates to:
  /// **'Syllabus'**
  String get routeSyllabus;

  /// No description provided for @routeCourseTab.
  ///
  /// In en, this message translates to:
  /// **'Course Tab'**
  String get routeCourseTab;

  /// No description provided for @routeConversation.
  ///
  /// In en, this message translates to:
  /// **'Conversation'**
  String get routeConversation;

  /// No description provided for @routeComposeMessage.
  ///
  /// In en, this message translates to:
  /// **'New Message'**
  String get routeComposeMessage;

  /// No description provided for @routeManageCourses.
  ///
  /// In en, this message translates to:
  /// **'Manage Courses'**
  String get routeManageCourses;

  /// No description provided for @routeDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloaded Files'**
  String get routeDownloads;

  /// No description provided for @routeAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get routeAbout;

  /// No description provided for @routeFilePreview.
  ///
  /// In en, this message translates to:
  /// **'File Preview'**
  String get routeFilePreview;

  /// No description provided for @routeWeb.
  ///
  /// In en, this message translates to:
  /// **'Web'**
  String get routeWeb;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @disclaimerAgreeCheckbox.
  ///
  /// In en, this message translates to:
  /// **'I have read and agree'**
  String get disclaimerAgreeCheckbox;

  /// No description provided for @onboardingContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get onboardingContinue;

  /// No description provided for @onboardingFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get onboardingFinish;

  /// No description provided for @canvasLoginTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Canvas'**
  String get canvasLoginTitle;

  /// No description provided for @canvasLoginDescription.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your University of Manchester account to view your to-dos, courses, assignments, and messages.'**
  String get canvasLoginDescription;

  /// No description provided for @canvasLoginButton.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Canvas'**
  String get canvasLoginButton;

  /// No description provided for @canvasLoginInProgress.
  ///
  /// In en, this message translates to:
  /// **'Signing in...'**
  String get canvasLoginInProgress;

  /// No description provided for @canvasLoginCancelled.
  ///
  /// In en, this message translates to:
  /// **'Sign-in was cancelled. Please try again.'**
  String get canvasLoginCancelled;

  /// No description provided for @featuresDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose any optional features you would like to enable. You can change these later in Settings.'**
  String get featuresDescription;

  /// No description provided for @featuresEmpty.
  ///
  /// In en, this message translates to:
  /// **'No optional features are available right now.'**
  String get featuresEmpty;

  /// No description provided for @optionalResourceBookerTitle.
  ///
  /// In en, this message translates to:
  /// **'Resource Booker'**
  String get optionalResourceBookerTitle;

  /// No description provided for @optionalResourceBookerDescription.
  ///
  /// In en, this message translates to:
  /// **'Book study rooms and teaching rooms with floor plans and live availability.'**
  String get optionalResourceBookerDescription;

  /// No description provided for @bookingNeedsLoginTitle.
  ///
  /// In en, this message translates to:
  /// **'Resource Booker session expired'**
  String get bookingNeedsLoginTitle;

  /// No description provided for @bookingToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get bookingToday;

  /// No description provided for @bookingLegendFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get bookingLegendFree;

  /// No description provided for @bookingLegendBusy.
  ///
  /// In en, this message translates to:
  /// **'Booked'**
  String get bookingLegendBusy;

  /// No description provided for @bookingLegendMine.
  ///
  /// In en, this message translates to:
  /// **'Mine'**
  String get bookingLegendMine;

  /// No description provided for @bookingMapReset.
  ///
  /// In en, this message translates to:
  /// **'Show whole floor'**
  String get bookingMapReset;

  /// No description provided for @bookingMyBookings.
  ///
  /// In en, this message translates to:
  /// **'My bookings'**
  String get bookingMyBookings;

  /// No description provided for @bookingTypeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This booking type is currently unavailable.'**
  String get bookingTypeUnavailable;

  /// No description provided for @bookingOtherRooms.
  ///
  /// In en, this message translates to:
  /// **'Other rooms'**
  String get bookingOtherRooms;

  /// No description provided for @bookingNoResources.
  ///
  /// In en, this message translates to:
  /// **'No bookable rooms are available for this booking type.'**
  String get bookingNoResources;

  /// No description provided for @bookingLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Load failed'**
  String get bookingLoadFailed;

  /// No description provided for @bookingCapacity.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}}'**
  String bookingCapacity(int count);

  /// No description provided for @bookingRoomFreeCount.
  ///
  /// In en, this message translates to:
  /// **'{free}/{total} rooms free'**
  String bookingRoomFreeCount(int free, int total);

  /// No description provided for @bookingLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get bookingLocation;

  /// No description provided for @bookingFloor.
  ///
  /// In en, this message translates to:
  /// **'Floor'**
  String get bookingFloor;

  /// No description provided for @bookingConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm booking'**
  String get bookingConfirmTitle;

  /// No description provided for @bookingDefaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Study'**
  String get bookingDefaultTitle;

  /// No description provided for @bookingTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get bookingTitleLabel;

  /// No description provided for @bookingTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a booking title'**
  String get bookingTitleRequired;

  /// No description provided for @bookingInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Booking notes'**
  String get bookingInfoTitle;

  /// No description provided for @bookingSubmit.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get bookingSubmit;

  /// No description provided for @bookingSlotTaken.
  ///
  /// In en, this message translates to:
  /// **'This slot was just booked. Pick another time.'**
  String get bookingSlotTaken;

  /// No description provided for @bookingGenericError.
  ///
  /// In en, this message translates to:
  /// **'Could not create the booking. Please try again.'**
  String get bookingGenericError;

  /// No description provided for @bookingFormLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the booking form.'**
  String get bookingFormLoadFailed;

  /// No description provided for @bookingWarningsTitle.
  ///
  /// In en, this message translates to:
  /// **'Booking warnings'**
  String get bookingWarningsTitle;

  /// No description provided for @bookingWarningsBody.
  ///
  /// In en, this message translates to:
  /// **'The server returned these warnings. Continue anyway?'**
  String get bookingWarningsBody;

  /// No description provided for @bookingWarningsContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get bookingWarningsContinue;

  /// No description provided for @bookingWebFallbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Fill this form on the website'**
  String get bookingWebFallbackTitle;

  /// No description provided for @bookingWebFallbackBody.
  ///
  /// In en, this message translates to:
  /// **'This booking type uses a form field the app cannot display. Open Resource Booker in your browser to complete the booking.'**
  String get bookingWebFallbackBody;

  /// No description provided for @bookingOpenInWeb.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get bookingOpenInWeb;

  /// No description provided for @bookingFieldRequired.
  ///
  /// In en, this message translates to:
  /// **'{field} is required'**
  String bookingFieldRequired(String field);

  /// No description provided for @bookingFieldRange.
  ///
  /// In en, this message translates to:
  /// **'{field} must be between {min} and {max}'**
  String bookingFieldRange(String field, String min, String max);

  /// No description provided for @bookingFieldInvalid.
  ///
  /// In en, this message translates to:
  /// **'{field} is invalid'**
  String bookingFieldInvalid(String field);

  /// No description provided for @bookingDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get bookingDateLabel;

  /// No description provided for @bookingTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get bookingTimeLabel;

  /// No description provided for @bookingCapacityLabel.
  ///
  /// In en, this message translates to:
  /// **'Capacity'**
  String get bookingCapacityLabel;

  /// No description provided for @bookingRoomLabel.
  ///
  /// In en, this message translates to:
  /// **'Room'**
  String get bookingRoomLabel;

  /// No description provided for @bookingNoBookings.
  ///
  /// In en, this message translates to:
  /// **'No upcoming bookings'**
  String get bookingNoBookings;

  /// No description provided for @bookingCancelTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel booking?'**
  String get bookingCancelTitle;

  /// No description provided for @bookingCancelBody.
  ///
  /// In en, this message translates to:
  /// **'This will cancel the booking.'**
  String get bookingCancelBody;

  /// No description provided for @bookingCancelReason.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get bookingCancelReason;

  /// No description provided for @bookingCancelConfirm.
  ///
  /// In en, this message translates to:
  /// **'Cancel booking'**
  String get bookingCancelConfirm;

  /// No description provided for @bookingKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep booking'**
  String get bookingKeep;

  /// No description provided for @bookingCancelFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t cancel the booking. Please try again.'**
  String get bookingCancelFailed;

  /// No description provided for @bookingCancelled.
  ///
  /// In en, this message translates to:
  /// **'Booking cancelled'**
  String get bookingCancelled;

  /// No description provided for @settingsSectionAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsSectionAccount;

  /// No description provided for @settingsAccountCanvas.
  ///
  /// In en, this message translates to:
  /// **'Canvas'**
  String get settingsAccountCanvas;

  /// No description provided for @settingsAccountResourceBooker.
  ///
  /// In en, this message translates to:
  /// **'Resource Booker'**
  String get settingsAccountResourceBooker;

  /// No description provided for @settingsRememberPassword.
  ///
  /// In en, this message translates to:
  /// **'Remember password'**
  String get settingsRememberPassword;

  /// No description provided for @settingsRememberPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Save your Resource Booker password on this device for automatic sign-in.'**
  String get settingsRememberPasswordHint;

  /// No description provided for @settingsRememberPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Remember password'**
  String get settingsRememberPasswordTitle;

  /// No description provided for @settingsRememberPasswordRisk.
  ///
  /// In en, this message translates to:
  /// **'Your password is stored in this device\'s secure storage. Anyone with access to this device could use it to sign in to Resource Booker. Turn this off if you share the device.'**
  String get settingsRememberPasswordRisk;

  /// No description provided for @settingsUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get settingsUsername;

  /// No description provided for @settingsPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get settingsPassword;

  /// No description provided for @settingsSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get settingsSignIn;

  /// No description provided for @settingsAccountSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get settingsAccountSignedIn;

  /// No description provided for @settingsAccountSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Session expired'**
  String get settingsAccountSessionExpired;

  /// No description provided for @settingsAccountSignedOut.
  ///
  /// In en, this message translates to:
  /// **'Signed out'**
  String get settingsAccountSignedOut;

  /// No description provided for @settingsRbEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable booking'**
  String get settingsRbEnable;

  /// No description provided for @settingsRbOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsRbOff;

  /// No description provided for @settingsRbSignOutHint.
  ///
  /// In en, this message translates to:
  /// **'Also forgets the saved password'**
  String get settingsRbSignOutHint;

  /// No description provided for @settingsRbSignOutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out of Resource Booker?'**
  String get settingsRbSignOutConfirmTitle;

  /// No description provided for @settingsRbSignOutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'You will need to sign in again to book, and the saved password will be forgotten. The Booking tab stays; you can turn it off above.'**
  String get settingsRbSignOutConfirmBody;

  /// No description provided for @settingsSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get settingsSignOut;

  /// No description provided for @settingsSignOutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out of Canvas?'**
  String get settingsSignOutConfirmTitle;

  /// No description provided for @settingsSignOutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'You will need to sign in again to use uomoe. Cached Canvas data on this device will be cleared.'**
  String get settingsSignOutConfirmBody;

  /// No description provided for @settingsSectionFeatures.
  ///
  /// In en, this message translates to:
  /// **'Optional features'**
  String get settingsSectionFeatures;

  /// No description provided for @settingsSectionCourses.
  ///
  /// In en, this message translates to:
  /// **'Courses'**
  String get settingsSectionCourses;

  /// No description provided for @settingsSectionMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get settingsSectionMessages;

  /// No description provided for @settingsMessagesTimelineTitle.
  ///
  /// In en, this message translates to:
  /// **'Timeline view'**
  String get settingsMessagesTimelineTitle;

  /// No description provided for @settingsMessagesTimelineSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show inbox messages and announcements together in chronological order'**
  String get settingsMessagesTimelineSubtitle;

  /// No description provided for @settingsSectionAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsSectionAppearance;

  /// No description provided for @settingsThemeTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsThemeTitle;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// No description provided for @settingsFontTitle.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get settingsFontTitle;

  /// No description provided for @settingsFontNotoSans.
  ///
  /// In en, this message translates to:
  /// **'Noto Sans'**
  String get settingsFontNotoSans;

  /// No description provided for @settingsFontSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get settingsFontSystem;

  /// No description provided for @settingsReduceMotionTitle.
  ///
  /// In en, this message translates to:
  /// **'Reduce motion'**
  String get settingsReduceMotionTitle;

  /// No description provided for @settingsReduceMotionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Simplify page transitions and disable button shape animations'**
  String get settingsReduceMotionSubtitle;

  /// No description provided for @settingsTextSizeTitle.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get settingsTextSizeTitle;

  /// No description provided for @settingsTextSizeSample.
  ///
  /// In en, this message translates to:
  /// **'The quick brown fox jumps over the lazy dog. 12345'**
  String get settingsTextSizeSample;

  /// No description provided for @settingsUiScaleTitle.
  ///
  /// In en, this message translates to:
  /// **'UI scale'**
  String get settingsUiScaleTitle;

  /// No description provided for @settingsUiScaleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Scales buttons, spacing, icons, and text. Applied when released.'**
  String get settingsUiScaleSubtitle;

  /// No description provided for @settingsSeedColorTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme colour'**
  String get settingsSeedColorTitle;

  /// No description provided for @settingsSeedColorUomPurple.
  ///
  /// In en, this message translates to:
  /// **'UOM Purple'**
  String get settingsSeedColorUomPurple;

  /// No description provided for @settingsSeedColorBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get settingsSeedColorBlue;

  /// No description provided for @settingsSeedColorTeal.
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get settingsSeedColorTeal;

  /// No description provided for @settingsSeedColorGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get settingsSeedColorGreen;

  /// No description provided for @settingsSeedColorOrange.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get settingsSeedColorOrange;

  /// No description provided for @settingsSeedColorRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get settingsSeedColorRed;

  /// No description provided for @settingsSeedColorPink.
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get settingsSeedColorPink;

  /// No description provided for @settingsSeedColorMono.
  ///
  /// In en, this message translates to:
  /// **'Monochrome'**
  String get settingsSeedColorMono;

  /// No description provided for @settingsSeedColorDynamic.
  ///
  /// In en, this message translates to:
  /// **'Follow wallpaper'**
  String get settingsSeedColorDynamic;

  /// No description provided for @settingsLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguageTitle;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get settingsLanguageSystem;

  /// No description provided for @settingsLanguageEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settingsLanguageEn;

  /// No description provided for @settingsLanguageZh.
  ///
  /// In en, this message translates to:
  /// **'中文'**
  String get settingsLanguageZh;

  /// No description provided for @settingsSectionStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get settingsSectionStorage;

  /// No description provided for @settingsSectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsSectionAbout;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get settingsVersion;

  /// No description provided for @settingsLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get settingsLicenses;

  /// No description provided for @aboutSourceCode.
  ///
  /// In en, this message translates to:
  /// **'Source code'**
  String get aboutSourceCode;

  /// No description provided for @aboutDevelopers.
  ///
  /// In en, this message translates to:
  /// **'Developers'**
  String get aboutDevelopers;

  /// No description provided for @aboutDescription.
  ///
  /// In en, this message translates to:
  /// **'An unofficial, 3rd party, open source utility app for The University of Manchester.'**
  String get aboutDescription;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @openInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get openInBrowser;

  /// No description provided for @openLink.
  ///
  /// In en, this message translates to:
  /// **'Open link'**
  String get openLink;

  /// No description provided for @codeBlockCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get codeBlockCopy;

  /// No description provided for @codeBlockCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get codeBlockCopied;

  /// No description provided for @webRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get webRefresh;

  /// No description provided for @webOpenedInSeparateWindow.
  ///
  /// In en, this message translates to:
  /// **'Opened in a separate window'**
  String get webOpenedInSeparateWindow;

  /// No description provided for @errorOpenLink.
  ///
  /// In en, this message translates to:
  /// **'Could not open link.'**
  String get errorOpenLink;

  /// No description provided for @todoShowCompleted.
  ///
  /// In en, this message translates to:
  /// **'Show completed'**
  String get todoShowCompleted;

  /// No description provided for @todoEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing due'**
  String get todoEmpty;

  /// No description provided for @todoGroupOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get todoGroupOverdue;

  /// No description provided for @todoGroupToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get todoGroupToday;

  /// No description provided for @todoGroupTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get todoGroupTomorrow;

  /// No description provided for @todoGroupThisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get todoGroupThisWeek;

  /// No description provided for @todoGroupLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get todoGroupLater;

  /// Collapsed todo group header with the number of hidden items.
  ///
  /// In en, this message translates to:
  /// **'{group} · {count}'**
  String todoGroupWithCount(String group, int count);

  /// No description provided for @todoMarkedComplete.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get todoMarkedComplete;

  /// No description provided for @todoMarkedIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Marked incomplete'**
  String get todoMarkedIncomplete;

  /// No description provided for @todoUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get todoUndo;

  /// No description provided for @coursesLayoutList.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get coursesLayoutList;

  /// No description provided for @coursesLayoutCard.
  ///
  /// In en, this message translates to:
  /// **'Cards'**
  String get coursesLayoutCard;

  /// No description provided for @coursesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No courses found'**
  String get coursesEmpty;

  /// No description provided for @coursesAllHidden.
  ///
  /// In en, this message translates to:
  /// **'All courses are hidden. Choose which courses to show in Manage Courses.'**
  String get coursesAllHidden;

  /// No description provided for @manageCoursesRestoreDefaults.
  ///
  /// In en, this message translates to:
  /// **'Restore defaults'**
  String get manageCoursesRestoreDefaults;

  /// No description provided for @manageCoursesRestoreConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore default courses?'**
  String get manageCoursesRestoreConfirmTitle;

  /// No description provided for @manageCoursesRestoreConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This will clear your custom course visibility and order and follow your Canvas favourites again.'**
  String get manageCoursesRestoreConfirmBody;

  /// No description provided for @manageCoursesDragHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder'**
  String get manageCoursesDragHint;

  /// No description provided for @courseTabsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No course sections available'**
  String get courseTabsEmpty;

  /// No description provided for @courseTabExternalHint.
  ///
  /// In en, this message translates to:
  /// **'This section opens in a web view.'**
  String get courseTabExternalHint;

  /// No description provided for @modulesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No modules yet'**
  String get modulesEmpty;

  /// No description provided for @modulesUnlocksAt.
  ///
  /// In en, this message translates to:
  /// **'Unlocks {date}'**
  String modulesUnlocksAt(String date);

  /// No description provided for @modulesRequires.
  ///
  /// In en, this message translates to:
  /// **'Requires: {modules}'**
  String modulesRequires(String modules);

  /// No description provided for @modulesItemCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get modulesItemCompleted;

  /// No description provided for @modulesItemRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get modulesItemRequired;

  /// No description provided for @modulesItemMustView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get modulesItemMustView;

  /// No description provided for @modulesItemMustSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get modulesItemMustSubmit;

  /// No description provided for @modulesItemMustContribute.
  ///
  /// In en, this message translates to:
  /// **'Contribute'**
  String get modulesItemMustContribute;

  /// No description provided for @modulesItemMinScore.
  ///
  /// In en, this message translates to:
  /// **'Score at least {score}'**
  String modulesItemMinScore(String score);

  /// No description provided for @modulesItemMustMarkDone.
  ///
  /// In en, this message translates to:
  /// **'Mark as done'**
  String get modulesItemMustMarkDone;

  /// No description provided for @modulesItemLockedSequence.
  ///
  /// In en, this message translates to:
  /// **'Complete previous items first'**
  String get modulesItemLockedSequence;

  /// No description provided for @modulesItemLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get modulesItemLocked;

  /// No description provided for @modulesItemPoints.
  ///
  /// In en, this message translates to:
  /// **'{points} pts'**
  String modulesItemPoints(String points);

  /// No description provided for @modulesItemDue.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String modulesItemDue(String date);

  /// Label for the previous module item at the bottom of course content.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get modulesSequencePrevious;

  /// Label for the next module item at the bottom of course content.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get modulesSequenceNext;

  /// No description provided for @pagesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No pages yet'**
  String get pagesEmpty;

  /// No description provided for @pagesFrontPageBadge.
  ///
  /// In en, this message translates to:
  /// **'Front page'**
  String get pagesFrontPageBadge;

  /// No description provided for @pageFrontPageEmpty.
  ///
  /// In en, this message translates to:
  /// **'This course does not have a front page.'**
  String get pageFrontPageEmpty;

  /// No description provided for @pageEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This page has no content.'**
  String get pageEmptyBody;

  /// No description provided for @pageUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Updated {date}'**
  String pageUpdatedAt(String date);

  /// No description provided for @syllabusEmpty.
  ///
  /// In en, this message translates to:
  /// **'No syllabus available'**
  String get syllabusEmpty;

  /// No description provided for @announcementsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No announcements yet'**
  String get announcementsEmpty;

  /// No description provided for @announcementEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This announcement has no content.'**
  String get announcementEmptyBody;

  /// No description provided for @assignmentStatusNotSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Not submitted'**
  String get assignmentStatusNotSubmitted;

  /// No description provided for @assignmentStatusSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get assignmentStatusSubmitted;

  /// No description provided for @assignmentStatusLate.
  ///
  /// In en, this message translates to:
  /// **'Late'**
  String get assignmentStatusLate;

  /// No description provided for @assignmentStatusMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get assignmentStatusMissing;

  /// No description provided for @assignmentStatusGraded.
  ///
  /// In en, this message translates to:
  /// **'Graded'**
  String get assignmentStatusGraded;

  /// No description provided for @assignmentStatusExcused.
  ///
  /// In en, this message translates to:
  /// **'Excused'**
  String get assignmentStatusExcused;

  /// No description provided for @assignmentsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No assignments yet'**
  String get assignmentsEmpty;

  /// No description provided for @assignmentsGroupUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get assignmentsGroupUpcoming;

  /// No description provided for @assignmentsGroupPast.
  ///
  /// In en, this message translates to:
  /// **'Past'**
  String get assignmentsGroupPast;

  /// No description provided for @assignmentsGroupNoDueDate.
  ///
  /// In en, this message translates to:
  /// **'No due date'**
  String get assignmentsGroupNoDueDate;

  /// No description provided for @assignmentDueAt.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String assignmentDueAt(String date);

  /// No description provided for @assignmentNoDueDate.
  ///
  /// In en, this message translates to:
  /// **'No due date'**
  String get assignmentNoDueDate;

  /// No description provided for @assignmentPoints.
  ///
  /// In en, this message translates to:
  /// **'{points} pts'**
  String assignmentPoints(String points);

  /// No description provided for @assignmentNotGraded.
  ///
  /// In en, this message translates to:
  /// **'Not graded'**
  String get assignmentNotGraded;

  /// No description provided for @assignmentGradeCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Grade'**
  String get assignmentGradeCardTitle;

  /// No description provided for @assignmentScoreOutOf.
  ///
  /// In en, this message translates to:
  /// **'{score} / {possible}'**
  String assignmentScoreOutOf(String score, String possible);

  /// No description provided for @assignmentLatestComment.
  ///
  /// In en, this message translates to:
  /// **'Latest comment'**
  String get assignmentLatestComment;

  /// No description provided for @assignmentViewSubmissions.
  ///
  /// In en, this message translates to:
  /// **'View submissions'**
  String get assignmentViewSubmissions;

  /// No description provided for @assignmentNoDescription.
  ///
  /// In en, this message translates to:
  /// **'No description provided.'**
  String get assignmentNoDescription;

  /// No description provided for @assignmentSubmitAction.
  ///
  /// In en, this message translates to:
  /// **'Submit assignment'**
  String get assignmentSubmitAction;

  /// No description provided for @assignmentOpenQuizAction.
  ///
  /// In en, this message translates to:
  /// **'Open quiz'**
  String get assignmentOpenQuizAction;

  /// No description provided for @assignmentOpenToolAction.
  ///
  /// In en, this message translates to:
  /// **'Open tool'**
  String get assignmentOpenToolAction;

  /// No description provided for @assignmentNoOnlineSubmission.
  ///
  /// In en, this message translates to:
  /// **'No online submission'**
  String get assignmentNoOnlineSubmission;

  /// No description provided for @submissionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No submissions yet'**
  String get submissionsEmpty;

  /// No description provided for @submissionsAttemptsSection.
  ///
  /// In en, this message translates to:
  /// **'Attempts'**
  String get submissionsAttemptsSection;

  /// No description provided for @submissionsCommentsSection.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get submissionsCommentsSection;

  /// No description provided for @submissionsCommentsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No comments yet'**
  String get submissionsCommentsEmpty;

  /// No description provided for @submissionAttemptNumber.
  ///
  /// In en, this message translates to:
  /// **'Attempt {number}'**
  String submissionAttemptNumber(int number);

  /// No description provided for @submissionAttemptUnnumbered.
  ///
  /// In en, this message translates to:
  /// **'Submission'**
  String get submissionAttemptUnnumbered;

  /// No description provided for @submissionSubmittedAt.
  ///
  /// In en, this message translates to:
  /// **'Submitted {date}'**
  String submissionSubmittedAt(String date);

  /// No description provided for @submissionNotSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Not submitted'**
  String get submissionNotSubmitted;

  /// No description provided for @submissionPendingGrade.
  ///
  /// In en, this message translates to:
  /// **'Not yet graded'**
  String get submissionPendingGrade;

  /// No description provided for @submissionCommentUnknownAuthor.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get submissionCommentUnknownAuthor;

  /// No description provided for @submitMethodLabel.
  ///
  /// In en, this message translates to:
  /// **'Submission method'**
  String get submitMethodLabel;

  /// No description provided for @submitTypeUpload.
  ///
  /// In en, this message translates to:
  /// **'File upload'**
  String get submitTypeUpload;

  /// No description provided for @submitTypeText.
  ///
  /// In en, this message translates to:
  /// **'Text entry'**
  String get submitTypeText;

  /// No description provided for @submitTypeUrl.
  ///
  /// In en, this message translates to:
  /// **'Website URL'**
  String get submitTypeUrl;

  /// No description provided for @submitTypeOpenTool.
  ///
  /// In en, this message translates to:
  /// **'External tool'**
  String get submitTypeOpenTool;

  /// No description provided for @submitPickFiles.
  ///
  /// In en, this message translates to:
  /// **'Choose files'**
  String get submitPickFiles;

  /// No description provided for @submitAddMoreFiles.
  ///
  /// In en, this message translates to:
  /// **'Add more files'**
  String get submitAddMoreFiles;

  /// No description provided for @submitNoFilesSelected.
  ///
  /// In en, this message translates to:
  /// **'No files selected'**
  String get submitNoFilesSelected;

  /// No description provided for @submitAllowedExtensions.
  ///
  /// In en, this message translates to:
  /// **'Allowed file types: {extensions}'**
  String submitAllowedExtensions(String extensions);

  /// No description provided for @submitRemoveFile.
  ///
  /// In en, this message translates to:
  /// **'Remove file'**
  String get submitRemoveFile;

  /// No description provided for @submitFileWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting...'**
  String get submitFileWaiting;

  /// No description provided for @submitFileUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading...'**
  String get submitFileUploading;

  /// No description provided for @submitFileUploaded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded'**
  String get submitFileUploaded;

  /// No description provided for @submitTextLabel.
  ///
  /// In en, this message translates to:
  /// **'Your response'**
  String get submitTextLabel;

  /// No description provided for @submitTextHint.
  ///
  /// In en, this message translates to:
  /// **'Write your submission here...'**
  String get submitTextHint;

  /// No description provided for @submitTextRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter some text before submitting.'**
  String get submitTextRequired;

  /// No description provided for @submitUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Website URL'**
  String get submitUrlLabel;

  /// No description provided for @submitUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://example.com'**
  String get submitUrlHint;

  /// No description provided for @submitUrlInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid http:// or https:// URL.'**
  String get submitUrlInvalid;

  /// No description provided for @submitButton.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get submitButton;

  /// No description provided for @submitSubmitting.
  ///
  /// In en, this message translates to:
  /// **'Submitting...'**
  String get submitSubmitting;

  /// No description provided for @submitSuccess.
  ///
  /// In en, this message translates to:
  /// **'Assignment submitted'**
  String get submitSuccess;

  /// No description provided for @submitFileReadError.
  ///
  /// In en, this message translates to:
  /// **'Could not read the selected file.'**
  String get submitFileReadError;

  /// No description provided for @discussionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No discussions yet'**
  String get discussionsEmpty;

  /// No description provided for @discussionNewAction.
  ///
  /// In en, this message translates to:
  /// **'New discussion'**
  String get discussionNewAction;

  /// No description provided for @discussionLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get discussionLoadMore;

  /// No description provided for @discussionPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get discussionPinned;

  /// No description provided for @discussionLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get discussionLocked;

  /// No description provided for @discussionRepliesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No replies} =1{1 reply} other{{count} replies}}'**
  String discussionRepliesCount(int count);

  /// No description provided for @discussionUnreadCount.
  ///
  /// In en, this message translates to:
  /// **'{count} unread'**
  String discussionUnreadCount(int count);

  /// No description provided for @discussionLastReplyAt.
  ///
  /// In en, this message translates to:
  /// **'Last reply {date}'**
  String discussionLastReplyAt(String date);

  /// No description provided for @discussionEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'No content.'**
  String get discussionEmptyBody;

  /// No description provided for @discussionRepliesHeader.
  ///
  /// In en, this message translates to:
  /// **'Replies'**
  String get discussionRepliesHeader;

  /// No description provided for @discussionRepliesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No replies yet'**
  String get discussionRepliesEmpty;

  /// No description provided for @discussionDeletedReply.
  ///
  /// In en, this message translates to:
  /// **'Deleted reply'**
  String get discussionDeletedReply;

  /// No description provided for @discussionReplyingTo.
  ///
  /// In en, this message translates to:
  /// **'Replying to {name}'**
  String discussionReplyingTo(String name);

  /// No description provided for @discussionUnknownAuthor.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get discussionUnknownAuthor;

  /// No description provided for @discussionReplyAction.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get discussionReplyAction;

  /// No description provided for @discussionReplyToTopicAction.
  ///
  /// In en, this message translates to:
  /// **'Reply to topic'**
  String get discussionReplyToTopicAction;

  /// No description provided for @discussionReplyHint.
  ///
  /// In en, this message translates to:
  /// **'Write a reply...'**
  String get discussionReplyHint;

  /// No description provided for @discussionReplySend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get discussionReplySend;

  /// No description provided for @discussionReplyPosted.
  ///
  /// In en, this message translates to:
  /// **'Reply posted'**
  String get discussionReplyPosted;

  /// No description provided for @discussionReplyEmptyError.
  ///
  /// In en, this message translates to:
  /// **'Please enter a reply.'**
  String get discussionReplyEmptyError;

  /// No description provided for @discussionLockedBanner.
  ///
  /// In en, this message translates to:
  /// **'This discussion is locked for replies.'**
  String get discussionLockedBanner;

  /// No description provided for @discussionAnonymousNotice.
  ///
  /// In en, this message translates to:
  /// **'Canvas hides replies to anonymous discussions from apps. Open this discussion in Canvas to read and reply.'**
  String get discussionAnonymousNotice;

  /// No description provided for @discussionOpenInCanvas.
  ///
  /// In en, this message translates to:
  /// **'Open in Canvas'**
  String get discussionOpenInCanvas;

  /// No description provided for @discussionUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'This discussion couldn\'t be loaded in the app. Open it in Canvas to continue.'**
  String get discussionUnavailableBody;

  /// No description provided for @discussionNewTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get discussionNewTitleLabel;

  /// No description provided for @discussionNewTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a discussion title'**
  String get discussionNewTitleHint;

  /// No description provided for @discussionNewTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a title.'**
  String get discussionNewTitleRequired;

  /// No description provided for @discussionNewBodyLabel.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get discussionNewBodyLabel;

  /// No description provided for @discussionNewBodyHint.
  ///
  /// In en, this message translates to:
  /// **'Write your discussion post...'**
  String get discussionNewBodyHint;

  /// No description provided for @discussionPostAction.
  ///
  /// In en, this message translates to:
  /// **'Post'**
  String get discussionPostAction;

  /// No description provided for @discussionPosting.
  ///
  /// In en, this message translates to:
  /// **'Posting...'**
  String get discussionPosting;

  /// No description provided for @discussionCreated.
  ///
  /// In en, this message translates to:
  /// **'Discussion created'**
  String get discussionCreated;

  /// No description provided for @gradesCurrentTotal.
  ///
  /// In en, this message translates to:
  /// **'Current grade'**
  String get gradesCurrentTotal;

  /// No description provided for @gradesHiddenByTeacher.
  ///
  /// In en, this message translates to:
  /// **'Hidden by teacher'**
  String get gradesHiddenByTeacher;

  /// No description provided for @gradesNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'No grade yet'**
  String get gradesNotAvailable;

  /// No description provided for @gradesStatusNotGraded.
  ///
  /// In en, this message translates to:
  /// **'Not graded'**
  String get gradesStatusNotGraded;

  /// No description provided for @filesUnavailableForCourse.
  ///
  /// In en, this message translates to:
  /// **'Files are not available for this course'**
  String get filesUnavailableForCourse;

  /// No description provided for @filesFolderEmpty.
  ///
  /// In en, this message translates to:
  /// **'This folder is empty'**
  String get filesFolderEmpty;

  /// No description provided for @filesFolderSubfoldersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 folder} other{{count} folders}}'**
  String filesFolderSubfoldersCount(int count);

  /// No description provided for @filesFolderFilesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String filesFolderFilesCount(int count);

  /// No description provided for @filesFolderFallbackName.
  ///
  /// In en, this message translates to:
  /// **'Folder #{id}'**
  String filesFolderFallbackName(int id);

  /// No description provided for @filesDownloadedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get filesDownloadedTooltip;

  /// No description provided for @filesNotDownloadedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Not downloaded'**
  String get filesNotDownloadedTooltip;

  /// No description provided for @filesLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get filesLoadMore;

  /// No description provided for @filesDeleteLocalCopy.
  ///
  /// In en, this message translates to:
  /// **'Delete local copy'**
  String get filesDeleteLocalCopy;

  /// No description provided for @filesDeleteLocalConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete local copy?'**
  String get filesDeleteLocalConfirmTitle;

  /// No description provided for @filesDeleteLocalConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Remove the downloaded copy of \"{name}\" from this device? You can download it again later.'**
  String filesDeleteLocalConfirmBody(String name);

  /// No description provided for @filesDeleteAction.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get filesDeleteAction;

  /// No description provided for @filesDeletedLocalCopy.
  ///
  /// In en, this message translates to:
  /// **'Deleted local copy'**
  String get filesDeletedLocalCopy;

  /// No description provided for @filePreviewOpenWith.
  ///
  /// In en, this message translates to:
  /// **'Open with…'**
  String get filePreviewOpenWith;

  /// No description provided for @filePreviewDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading file…'**
  String get filePreviewDownloading;

  /// No description provided for @filePreviewLoadingPreview.
  ///
  /// In en, this message translates to:
  /// **'Loading preview…'**
  String get filePreviewLoadingPreview;

  /// No description provided for @filePreviewOpenedExternallyTitle.
  ///
  /// In en, this message translates to:
  /// **'Opened in external app'**
  String get filePreviewOpenedExternallyTitle;

  /// No description provided for @filePreviewOpenedExternallyBody.
  ///
  /// In en, this message translates to:
  /// **'This file was downloaded and opened with another app on your device.'**
  String get filePreviewOpenedExternallyBody;

  /// No description provided for @filePreviewOpenedInWebTitle.
  ///
  /// In en, this message translates to:
  /// **'Opened in web preview'**
  String get filePreviewOpenedInWebTitle;

  /// No description provided for @filePreviewOpenedInWebBody.
  ///
  /// In en, this message translates to:
  /// **'This document opened in Canvas DocViewer.'**
  String get filePreviewOpenedInWebBody;

  /// No description provided for @filePreviewOpenAgain.
  ///
  /// In en, this message translates to:
  /// **'Open again'**
  String get filePreviewOpenAgain;

  /// No description provided for @filePreviewOpenOnCanvas.
  ///
  /// In en, this message translates to:
  /// **'Open on Canvas'**
  String get filePreviewOpenOnCanvas;

  /// No description provided for @filePreviewMetadataUnavailable.
  ///
  /// In en, this message translates to:
  /// **'File details are unavailable directly from this link. Opening on Canvas instead.'**
  String get filePreviewMetadataUnavailable;

  /// No description provided for @filePreviewCouldNotOpenExternally.
  ///
  /// In en, this message translates to:
  /// **'No app could open this file.'**
  String get filePreviewCouldNotOpenExternally;

  /// No description provided for @filePreviewPdfError.
  ///
  /// In en, this message translates to:
  /// **'Could not render this PDF file.'**
  String get filePreviewPdfError;

  /// No description provided for @filePreviewImageError.
  ///
  /// In en, this message translates to:
  /// **'Could not load this image.'**
  String get filePreviewImageError;

  /// No description provided for @downloadsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No downloaded files'**
  String get downloadsEmpty;

  /// No description provided for @downloadsTotalSize.
  ///
  /// In en, this message translates to:
  /// **'Total storage used: {size}'**
  String downloadsTotalSize(String size);

  /// No description provided for @downloadsFileCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String downloadsFileCount(int count);

  /// No description provided for @downloadsDeleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete all'**
  String get downloadsDeleteAll;

  /// No description provided for @downloadsDeleteAllConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete all downloaded files?'**
  String get downloadsDeleteAllConfirmTitle;

  /// No description provided for @downloadsDeleteAllConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This will remove all {count} downloaded files ({size}) from this device.'**
  String downloadsDeleteAllConfirmBody(int count, String size);

  /// No description provided for @downloadsDeletedAll.
  ///
  /// In en, this message translates to:
  /// **'Deleted all downloaded files'**
  String get downloadsDeletedAll;

  /// No description provided for @fileShowInFolder.
  ///
  /// In en, this message translates to:
  /// **'Show in folder'**
  String get fileShowInFolder;

  /// No description provided for @fileShowInFolderFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the file\'s folder.'**
  String get fileShowInFolderFailed;

  /// No description provided for @filePreviewUnsupportedTitle.
  ///
  /// In en, this message translates to:
  /// **'No in-app preview'**
  String get filePreviewUnsupportedTitle;

  /// No description provided for @filePreviewUnsupportedBody.
  ///
  /// In en, this message translates to:
  /// **'This file type can\'t be shown in the app. Use the button at the top right to open or share it.'**
  String get filePreviewUnsupportedBody;

  /// No description provided for @fileShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get fileShare;

  /// No description provided for @fileOpenWithDefaultApp.
  ///
  /// In en, this message translates to:
  /// **'Open with default app'**
  String get fileOpenWithDefaultApp;

  /// No description provided for @fileShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open or share this file.'**
  String get fileShareFailed;

  /// No description provided for @downloadsVideos.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get downloadsVideos;

  /// No description provided for @messagesSegmentInbox.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get messagesSegmentInbox;

  /// No description provided for @messagesSegmentAnnouncements.
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get messagesSegmentAnnouncements;

  /// No description provided for @messagesFilterInbox.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get messagesFilterInbox;

  /// No description provided for @messagesFilterUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get messagesFilterUnread;

  /// No description provided for @messagesFilterSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get messagesFilterSent;

  /// No description provided for @messagesFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get messagesFilterLabel;

  /// No description provided for @messagesNewAction.
  ///
  /// In en, this message translates to:
  /// **'New message'**
  String get messagesNewAction;

  /// No description provided for @messagesInboxEmpty.
  ///
  /// In en, this message translates to:
  /// **'No messages'**
  String get messagesInboxEmpty;

  /// No description provided for @messagesUnreadEmpty.
  ///
  /// In en, this message translates to:
  /// **'No unread messages'**
  String get messagesUnreadEmpty;

  /// No description provided for @messagesSentEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sent messages'**
  String get messagesSentEmpty;

  /// No description provided for @messagesTimelineEmpty.
  ///
  /// In en, this message translates to:
  /// **'No messages or recent announcements'**
  String get messagesTimelineEmpty;

  /// No description provided for @messagesAnnouncementsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No announcements in the last 30 days'**
  String get messagesAnnouncementsEmpty;

  /// No description provided for @messagesLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get messagesLoadMore;

  /// No description provided for @messagesNoSubject.
  ///
  /// In en, this message translates to:
  /// **'(No subject)'**
  String get messagesNoSubject;

  /// No description provided for @messagesUnknownAuthor.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get messagesUnknownAuthor;

  /// No description provided for @messagesSelectPrompt.
  ///
  /// In en, this message translates to:
  /// **'Select a conversation or announcement'**
  String get messagesSelectPrompt;

  /// No description provided for @messagesConversationEmpty.
  ///
  /// In en, this message translates to:
  /// **'No messages in this conversation'**
  String get messagesConversationEmpty;

  /// No description provided for @messagesAttachmentsLabel.
  ///
  /// In en, this message translates to:
  /// **'Attachments'**
  String get messagesAttachmentsLabel;

  /// No description provided for @messagesAttachFiles.
  ///
  /// In en, this message translates to:
  /// **'Attach files'**
  String get messagesAttachFiles;

  /// No description provided for @messagesRemoveAttachment.
  ///
  /// In en, this message translates to:
  /// **'Remove attachment'**
  String get messagesRemoveAttachment;

  /// No description provided for @messagesReplyHint.
  ///
  /// In en, this message translates to:
  /// **'Write a reply…'**
  String get messagesReplyHint;

  /// No description provided for @messagesReplySend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get messagesReplySend;

  /// No description provided for @messagesReplySent.
  ///
  /// In en, this message translates to:
  /// **'Reply sent'**
  String get messagesReplySent;

  /// No description provided for @messagesComposeCourseLabel.
  ///
  /// In en, this message translates to:
  /// **'Course'**
  String get messagesComposeCourseLabel;

  /// No description provided for @messagesComposeCourseHint.
  ///
  /// In en, this message translates to:
  /// **'Select a course'**
  String get messagesComposeCourseHint;

  /// No description provided for @messagesComposeNoCourses.
  ///
  /// In en, this message translates to:
  /// **'No visible courses available to message.'**
  String get messagesComposeNoCourses;

  /// No description provided for @messagesComposeRecipientsLabel.
  ///
  /// In en, this message translates to:
  /// **'Recipients'**
  String get messagesComposeRecipientsLabel;

  /// No description provided for @messagesComposeRecipientSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search people in this course…'**
  String get messagesComposeRecipientSearchHint;

  /// No description provided for @messagesComposeSelectCourseFirst.
  ///
  /// In en, this message translates to:
  /// **'Select a course first to search recipients.'**
  String get messagesComposeSelectCourseFirst;

  /// No description provided for @messagesComposeNoRecipientsFound.
  ///
  /// In en, this message translates to:
  /// **'No matching recipients found'**
  String get messagesComposeNoRecipientsFound;

  /// No description provided for @messagesComposeSubjectLabel.
  ///
  /// In en, this message translates to:
  /// **'Subject'**
  String get messagesComposeSubjectLabel;

  /// No description provided for @messagesComposeSubjectHint.
  ///
  /// In en, this message translates to:
  /// **'Subject (optional)'**
  String get messagesComposeSubjectHint;

  /// No description provided for @messagesComposeBodyLabel.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get messagesComposeBodyLabel;

  /// No description provided for @messagesComposeBodyHint.
  ///
  /// In en, this message translates to:
  /// **'Write your message…'**
  String get messagesComposeBodyHint;

  /// No description provided for @messagesComposeSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get messagesComposeSend;

  /// No description provided for @messagesComposeSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get messagesComposeSending;

  /// No description provided for @messagesComposeSent.
  ///
  /// In en, this message translates to:
  /// **'Message sent'**
  String get messagesComposeSent;

  /// No description provided for @messagesFileReadError.
  ///
  /// In en, this message translates to:
  /// **'Could not read the selected file.'**
  String get messagesFileReadError;

  /// No description provided for @lectureRecording.
  ///
  /// In en, this message translates to:
  /// **'Lecture recording'**
  String get lectureRecording;

  /// No description provided for @studioVideo.
  ///
  /// In en, this message translates to:
  /// **'Canvas Studio video'**
  String get studioVideo;

  /// No description provided for @canvasVideo.
  ///
  /// In en, this message translates to:
  /// **'Canvas video'**
  String get canvasVideo;

  /// No description provided for @videoOpenInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get videoOpenInBrowser;

  /// No description provided for @videoRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get videoRetry;

  /// No description provided for @videoLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this recording'**
  String get videoLoadFailed;

  /// No description provided for @videoCaptions.
  ///
  /// In en, this message translates to:
  /// **'Captions'**
  String get videoCaptions;

  /// No description provided for @videoSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get videoSpeed;

  /// No description provided for @videoFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get videoFullscreen;

  /// No description provided for @videoExitFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get videoExitFullscreen;

  /// No description provided for @videoDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get videoDownload;

  /// No description provided for @videoCancelDownload.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get videoCancelDownload;

  /// No description provided for @videoDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get videoDownloaded;

  /// No description provided for @videoDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed'**
  String get videoDownloadFailed;

  /// No description provided for @updateDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'New version {version} available'**
  String updateDialogTitle(String version);

  /// No description provided for @updateDialogCurrentVersion.
  ///
  /// In en, this message translates to:
  /// **'Current version {version}'**
  String updateDialogCurrentVersion(String version);

  /// No description provided for @updateDialogNoNotes.
  ///
  /// In en, this message translates to:
  /// **'No release notes provided for this version.'**
  String get updateDialogNoNotes;

  /// No description provided for @updateDialogAllReleases.
  ///
  /// In en, this message translates to:
  /// **'View all release notes'**
  String get updateDialogAllReleases;

  /// No description provided for @updateSkipVersion.
  ///
  /// In en, this message translates to:
  /// **'Skip this version'**
  String get updateSkipVersion;

  /// No description provided for @updateClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get updateClose;

  /// No description provided for @updateInstall.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get updateInstall;

  /// No description provided for @updateOpenDownloadPage.
  ///
  /// In en, this message translates to:
  /// **'Go to download'**
  String get updateOpenDownloadPage;

  /// No description provided for @updateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading {received} / {total}'**
  String updateDownloading(String received, String total);

  /// No description provided for @updateVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying checksum…'**
  String get updateVerifying;

  /// No description provided for @updateNeedsPermission.
  ///
  /// In en, this message translates to:
  /// **'Allow installing unknown apps in system settings to continue.'**
  String get updateNeedsPermission;

  /// No description provided for @updateOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get updateOpenSettings;

  /// No description provided for @updateInstalling.
  ///
  /// In en, this message translates to:
  /// **'Starting installer…'**
  String get updateInstalling;

  /// No description provided for @updateInstallerLaunched.
  ///
  /// In en, this message translates to:
  /// **'System installer opened. If you cancelled it, you can open it again.'**
  String get updateInstallerLaunched;

  /// No description provided for @updateReinstall.
  ///
  /// In en, this message translates to:
  /// **'Install again'**
  String get updateReinstall;

  /// No description provided for @updateCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get updateCancel;

  /// No description provided for @updateRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get updateRetry;

  /// No description provided for @updateFailedNoAsset.
  ///
  /// In en, this message translates to:
  /// **'No compatible APK found for this device.'**
  String get updateFailedNoAsset;

  /// No description provided for @updateFailedNetwork.
  ///
  /// In en, this message translates to:
  /// **'Download failed due to a network error.'**
  String get updateFailedNetwork;

  /// No description provided for @updateFailedChecksum.
  ///
  /// In en, this message translates to:
  /// **'Could not verify the APK checksum.'**
  String get updateFailedChecksum;

  /// No description provided for @updateFailedInstall.
  ///
  /// In en, this message translates to:
  /// **'Could not start the system installer.'**
  String get updateFailedInstall;

  /// No description provided for @updateUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You are up to date'**
  String get updateUpToDate;

  /// No description provided for @updateCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check for updates'**
  String get updateCheckFailed;

  /// No description provided for @settingsAutoCheckUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates automatically'**
  String get settingsAutoCheckUpdates;

  /// No description provided for @aboutCheckForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get aboutCheckForUpdates;

  /// No description provided for @aboutReleaseNotes.
  ///
  /// In en, this message translates to:
  /// **'Release notes'**
  String get aboutReleaseNotes;

  /// No description provided for @aboutReleaseNotesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unable to load release notes'**
  String get aboutReleaseNotesUnavailable;

  /// No description provided for @notificationDueBody.
  ///
  /// In en, this message translates to:
  /// **'{course} · due in {duration}'**
  String notificationDueBody(String course, String duration);

  /// No description provided for @notificationDueBodyNoCourse.
  ///
  /// In en, this message translates to:
  /// **'Due in {duration}'**
  String notificationDueBodyNoCourse(String duration);

  /// No description provided for @notificationInboxBody.
  ///
  /// In en, this message translates to:
  /// **'{course}: {preview}'**
  String notificationInboxBody(String course, String preview);

  /// No description provided for @notificationNewMessage.
  ///
  /// In en, this message translates to:
  /// **'New message'**
  String get notificationNewMessage;

  /// No description provided for @notificationSessionExpiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Canvas sign-in expired'**
  String get notificationSessionExpiredTitle;

  /// No description provided for @notificationSessionExpiredBody.
  ///
  /// In en, this message translates to:
  /// **'Open uomoe to sign in again'**
  String get notificationSessionExpiredBody;

  /// No description provided for @notificationChannelDue.
  ///
  /// In en, this message translates to:
  /// **'Due reminders'**
  String get notificationChannelDue;

  /// No description provided for @notificationChannelInbox.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get notificationChannelInbox;

  /// No description provided for @notificationChannelAnnouncements.
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get notificationChannelAnnouncements;

  /// No description provided for @notificationChannelAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get notificationChannelAccount;

  /// No description provided for @dueLeadOneHour.
  ///
  /// In en, this message translates to:
  /// **'1 hour'**
  String get dueLeadOneHour;

  /// No description provided for @dueLeadThreeHours.
  ///
  /// In en, this message translates to:
  /// **'3 hours'**
  String get dueLeadThreeHours;

  /// No description provided for @dueLeadOneDay.
  ///
  /// In en, this message translates to:
  /// **'1 day'**
  String get dueLeadOneDay;

  /// No description provided for @dueLeadTwoDays.
  ///
  /// In en, this message translates to:
  /// **'2 days'**
  String get dueLeadTwoDays;

  /// No description provided for @settingsSectionNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsSectionNotifications;

  /// No description provided for @settingsNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsNotificationsTitle;

  /// No description provided for @settingsNotifyDueTitle.
  ///
  /// In en, this message translates to:
  /// **'Due date reminders'**
  String get settingsNotifyDueTitle;

  /// No description provided for @settingsDueLeadsTitle.
  ///
  /// In en, this message translates to:
  /// **'Remind me before'**
  String get settingsDueLeadsTitle;

  /// No description provided for @settingsDueLeadsOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsDueLeadsOff;

  /// No description provided for @settingsDueLeadsSeparator.
  ///
  /// In en, this message translates to:
  /// **', '**
  String get settingsDueLeadsSeparator;

  /// No description provided for @settingsDueLeadsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get settingsDueLeadsSave;

  /// No description provided for @settingsNotifyInboxTitle.
  ///
  /// In en, this message translates to:
  /// **'New messages'**
  String get settingsNotifyInboxTitle;

  /// No description provided for @settingsNotifyAnnouncementsTitle.
  ///
  /// In en, this message translates to:
  /// **'New announcements'**
  String get settingsNotifyAnnouncementsTitle;

  /// No description provided for @settingsNotificationsDesktopHint.
  ///
  /// In en, this message translates to:
  /// **'Notifications only arrive while uomoe is running'**
  String get settingsNotificationsDesktopHint;

  /// No description provided for @settingsNotificationsPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Notification permission denied. Enable it in system settings.'**
  String get settingsNotificationsPermissionDenied;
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
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
