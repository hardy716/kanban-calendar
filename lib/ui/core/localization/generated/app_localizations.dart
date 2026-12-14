import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ko.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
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

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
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
    Locale('ko'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Kanban Calendar'**
  String get appTitle;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @notSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get notSet;

  /// No description provided for @noTasks.
  ///
  /// In en, this message translates to:
  /// **'No tasks'**
  String get noTasks;

  /// No description provided for @myBoards.
  ///
  /// In en, this message translates to:
  /// **'My Boards'**
  String get myBoards;

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @boards.
  ///
  /// In en, this message translates to:
  /// **'Boards'**
  String get boards;

  /// No description provided for @newBoard.
  ///
  /// In en, this message translates to:
  /// **'New Board'**
  String get newBoard;

  /// No description provided for @boardName.
  ///
  /// In en, this message translates to:
  /// **'Board Name'**
  String get boardName;

  /// No description provided for @enterBoardName.
  ///
  /// In en, this message translates to:
  /// **'Enter board name'**
  String get enterBoardName;

  /// No description provided for @editBoard.
  ///
  /// In en, this message translates to:
  /// **'Edit Board'**
  String get editBoard;

  /// No description provided for @color.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get color;

  /// No description provided for @boardVisibility.
  ///
  /// In en, this message translates to:
  /// **'Visibility'**
  String get boardVisibility;

  /// No description provided for @deleteBoard.
  ///
  /// In en, this message translates to:
  /// **'Delete Board'**
  String get deleteBoard;

  /// No description provided for @deleteBoardConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete \"{name}\"?'**
  String deleteBoardConfirm(String name);

  /// No description provided for @deleteBoardTaskLine.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{} =1{1 task will also be deleted.} other{{count} tasks will also be deleted.}}'**
  String deleteBoardTaskLine(int count);

  /// No description provided for @allTasksAlsoDeleted.
  ///
  /// In en, this message translates to:
  /// **'All tasks in this board will also be deleted.'**
  String get allTasksAlsoDeleted;

  /// No description provided for @errorLoadingBoards.
  ///
  /// In en, this message translates to:
  /// **'Error loading boards'**
  String get errorLoadingBoards;

  /// No description provided for @noBoardsYet.
  ///
  /// In en, this message translates to:
  /// **'No boards yet'**
  String get noBoardsYet;

  /// No description provided for @createFirstBoard.
  ///
  /// In en, this message translates to:
  /// **'Create your first board to get started'**
  String get createFirstBoard;

  /// No description provided for @createdAgo.
  ///
  /// In en, this message translates to:
  /// **'Created {time}'**
  String createdAgo(String time);

  /// No description provided for @addTask.
  ///
  /// In en, this message translates to:
  /// **'Add Task'**
  String get addTask;

  /// No description provided for @editTask.
  ///
  /// In en, this message translates to:
  /// **'Edit Task'**
  String get editTask;

  /// No description provided for @viewTask.
  ///
  /// In en, this message translates to:
  /// **'View Task'**
  String get viewTask;

  /// No description provided for @viewerReadOnlyNotice.
  ///
  /// In en, this message translates to:
  /// **'View only — editor access or higher is required to make changes'**
  String get viewerReadOnlyNotice;

  /// No description provided for @errorLoadingTasks.
  ///
  /// In en, this message translates to:
  /// **'Error loading tasks'**
  String get errorLoadingTasks;

  /// No description provided for @dropHere.
  ///
  /// In en, this message translates to:
  /// **'Drop here'**
  String get dropHere;

  /// No description provided for @dropHereToDelete.
  ///
  /// In en, this message translates to:
  /// **'Drop here to delete'**
  String get dropHereToDelete;

  /// No description provided for @noTasksInRange.
  ///
  /// In en, this message translates to:
  /// **'No tasks in the selected date range'**
  String get noTasksInRange;

  /// No description provided for @clearFilter.
  ///
  /// In en, this message translates to:
  /// **'Clear filter'**
  String get clearFilter;

  /// No description provided for @taskDeleted.
  ///
  /// In en, this message translates to:
  /// **'Task deleted'**
  String get taskDeleted;

  /// No description provided for @dateRange.
  ///
  /// In en, this message translates to:
  /// **'Date range'**
  String get dateRange;

  /// No description provided for @taskCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 task} other{{count} tasks}}'**
  String taskCount(int count);

  /// No description provided for @errorLoadingCalendar.
  ///
  /// In en, this message translates to:
  /// **'Error loading calendar'**
  String get errorLoadingCalendar;

  /// No description provided for @tasksInView.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 task in view} other{{count} tasks in view}}'**
  String tasksInView(int count);

  /// No description provided for @viewModeDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get viewModeDay;

  /// No description provided for @viewModeWeek.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get viewModeWeek;

  /// No description provided for @viewModeMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get viewModeMonth;

  /// No description provided for @viewMode.
  ///
  /// In en, this message translates to:
  /// **'View mode'**
  String get viewMode;

  /// No description provided for @unscheduledCount.
  ///
  /// In en, this message translates to:
  /// **'Unscheduled ({count})'**
  String unscheduledCount(int count);

  /// No description provided for @moreCount.
  ///
  /// In en, this message translates to:
  /// **'+{count} more'**
  String moreCount(int count);

  /// Affordance shown under a truncated task description on a card
  ///
  /// In en, this message translates to:
  /// **'more...'**
  String get showMore;

  /// No description provided for @taskTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get taskTitle;

  /// No description provided for @enterTaskTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter task title'**
  String get enterTaskTitle;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @enterTaskDescription.
  ///
  /// In en, this message translates to:
  /// **'Enter task description'**
  String get enterTaskDescription;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @board.
  ///
  /// In en, this message translates to:
  /// **'Board'**
  String get board;

  /// No description provided for @startDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get startDate;

  /// No description provided for @dueDate.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get dueDate;

  /// No description provided for @dueBeforeStart.
  ///
  /// In en, this message translates to:
  /// **'Due date must not be before the start date'**
  String get dueBeforeStart;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePassword;

  /// No description provided for @changePasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get changePasswordTitle;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountWarning.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your account, all your boards, and all your tasks. This cannot be undone.'**
  String get deleteAccountWarning;

  /// No description provided for @enterPasswordToConfirm.
  ///
  /// In en, this message translates to:
  /// **'Enter your password to confirm.'**
  String get enterPasswordToConfirm;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @pleaseEnterPasswordDot.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password.'**
  String get pleaseEnterPasswordDot;

  /// No description provided for @incorrectPasswordDot.
  ///
  /// In en, this message translates to:
  /// **'Incorrect password.'**
  String get incorrectPasswordDot;

  /// No description provided for @blockedByGroupOwnershipDot.
  ///
  /// In en, this message translates to:
  /// **'You cannot delete your account while you own a group with other members ({groupNames}). Remove all other members from the group management screen first.'**
  String blockedByGroupOwnershipDot(String groupNames);

  /// No description provided for @currentPassword.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get currentPassword;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @confirmNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm new password'**
  String get confirmNewPassword;

  /// No description provided for @pleaseEnterCurrentPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter your current password'**
  String get pleaseEnterCurrentPassword;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDoNotMatch;

  /// No description provided for @passwordChanged.
  ///
  /// In en, this message translates to:
  /// **'Password changed.'**
  String get passwordChanged;

  /// No description provided for @currentPasswordIncorrect.
  ///
  /// In en, this message translates to:
  /// **'Current password is incorrect.'**
  String get currentPasswordIncorrect;

  /// No description provided for @serverRejectedPassword.
  ///
  /// In en, this message translates to:
  /// **'The server rejected that password. Try a different one.'**
  String get serverRejectedPassword;

  /// No description provided for @pleaseEnterNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter a new password'**
  String get pleaseEnterNewPassword;

  /// No description provided for @useAtLeastChars.
  ///
  /// In en, this message translates to:
  /// **'Use at least {count} characters'**
  String useAtLeastChars(int count);

  /// No description provided for @includeLowercase.
  ///
  /// In en, this message translates to:
  /// **'Include at least one lowercase letter'**
  String get includeLowercase;

  /// No description provided for @includeNumber.
  ///
  /// In en, this message translates to:
  /// **'Include at least one number'**
  String get includeNumber;

  /// No description provided for @includeSymbol.
  ///
  /// In en, this message translates to:
  /// **'Include at least one symbol (e.g. ! @ #)'**
  String get includeSymbol;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @enterYourEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter your email'**
  String get enterYourEmail;

  /// No description provided for @enterYourPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get enterYourPassword;

  /// No description provided for @pleaseEnterEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter your email'**
  String get pleaseEnterEmail;

  /// No description provided for @pleaseEnterValidEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email'**
  String get pleaseEnterValidEmail;

  /// No description provided for @pleaseEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password'**
  String get pleaseEnterPassword;

  /// No description provided for @invalidEmailOrPassword.
  ///
  /// In en, this message translates to:
  /// **'Invalid email or password'**
  String get invalidEmailOrPassword;

  /// No description provided for @emailAlreadyRegistered.
  ///
  /// In en, this message translates to:
  /// **'This email is already registered'**
  String get emailAlreadyRegistered;

  /// No description provided for @invalidEmailFormat.
  ///
  /// In en, this message translates to:
  /// **'Invalid email format'**
  String get invalidEmailFormat;

  /// No description provided for @passwordTooWeak.
  ///
  /// In en, this message translates to:
  /// **'Password is too weak'**
  String get passwordTooWeak;

  /// No description provided for @passwordResetSent.
  ///
  /// In en, this message translates to:
  /// **'Password reset email sent.'**
  String get passwordResetSent;

  /// No description provided for @resetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset Password?'**
  String get resetPassword;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get createAccount;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Login'**
  String get alreadyHaveAccount;

  /// No description provided for @dontHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? Create one'**
  String get dontHaveAccount;

  /// No description provided for @verifyYourEmail.
  ///
  /// In en, this message translates to:
  /// **'Verify Your Email'**
  String get verifyYourEmail;

  /// No description provided for @verificationSentBody.
  ///
  /// In en, this message translates to:
  /// **'We sent a verification email to your inbox.'**
  String get verificationSentBody;

  /// No description provided for @clickLinkThenTap.
  ///
  /// In en, this message translates to:
  /// **'Please click the verification link in the email, then tap the button below to continue.'**
  String get clickLinkThenTap;

  /// No description provided for @resendEmail.
  ///
  /// In en, this message translates to:
  /// **'Resend Email'**
  String get resendEmail;

  /// No description provided for @iveVerified.
  ///
  /// In en, this message translates to:
  /// **'I\'ve Verified'**
  String get iveVerified;

  /// No description provided for @emailNotVerifiedYet.
  ///
  /// In en, this message translates to:
  /// **'Email not verified yet. Please check your inbox.'**
  String get emailNotVerifiedYet;

  /// No description provided for @verificationEmailSent.
  ///
  /// In en, this message translates to:
  /// **'Verification email sent!'**
  String get verificationEmailSent;

  /// No description provided for @errorPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission to do that.'**
  String get errorPermissionDenied;

  /// No description provided for @errorUnauthenticated.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please sign in again.'**
  String get errorUnauthenticated;

  /// No description provided for @errorEmailNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Please verify your email first. Check your inbox.'**
  String get errorEmailNotVerified;

  /// No description provided for @errorNetworkUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the network. Check your connection.'**
  String get errorNetworkUnavailable;

  /// No description provided for @errorNotFound.
  ///
  /// In en, this message translates to:
  /// **'That item no longer exists.'**
  String get errorNotFound;

  /// No description provided for @errorTooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please wait a moment and try again.'**
  String get errorTooManyRequests;

  /// Title of the screen shown for an unknown route
  ///
  /// In en, this message translates to:
  /// **'Page not found'**
  String get pageNotFound;

  /// No description provided for @pageNotFoundBody.
  ///
  /// In en, this message translates to:
  /// **'The address may be wrong, or the page may have moved.'**
  String get pageNotFoundBody;

  /// No description provided for @goToMyBoards.
  ///
  /// In en, this message translates to:
  /// **'Go to my boards'**
  String get goToMyBoards;

  /// No description provided for @errorUnexpected.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong.'**
  String get errorUnexpected;

  /// No description provided for @lightMode.
  ///
  /// In en, this message translates to:
  /// **'Light mode'**
  String get lightMode;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark mode'**
  String get darkMode;

  /// No description provided for @switchToKorean.
  ///
  /// In en, this message translates to:
  /// **'한국어로 전환'**
  String get switchToKorean;

  /// No description provided for @switchToEnglish.
  ///
  /// In en, this message translates to:
  /// **'Switch to English'**
  String get switchToEnglish;

  /// TaskStatus.backlog의 칸 제목
  ///
  /// In en, this message translates to:
  /// **'Backlog'**
  String get statusBacklog;

  /// No description provided for @statusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get statusReady;

  /// No description provided for @statusInProgress.
  ///
  /// In en, this message translates to:
  /// **'In Progress'**
  String get statusInProgress;

  /// No description provided for @statusInReview.
  ///
  /// In en, this message translates to:
  /// **'In Review'**
  String get statusInReview;

  /// No description provided for @statusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get statusDone;

  /// No description provided for @statusFix.
  ///
  /// In en, this message translates to:
  /// **'Fix'**
  String get statusFix;

  /// 날짜 범위 라벨의 일수. 양 끝을 포함한다
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String dayCount(int count);

  /// 달력 이전 버튼의 툴팁. 단위를 치환하지 않고 모드별로 따로 적는다 — 한국어는 '이전 일'이 아니라 '이전 날'이고, 어순·조사가 자리표시자로는 표현되지 않는다
  ///
  /// In en, this message translates to:
  /// **'Previous day'**
  String get previousDay;

  /// No description provided for @previousWeek.
  ///
  /// In en, this message translates to:
  /// **'Previous week'**
  String get previousWeek;

  /// No description provided for @previousMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get previousMonth;

  /// No description provided for @nextDay.
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get nextDay;

  /// No description provided for @nextWeek.
  ///
  /// In en, this message translates to:
  /// **'Next week'**
  String get nextWeek;

  /// No description provided for @nextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get nextMonth;

  /// AppBar 설정 메뉴 버튼의 툴팁
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @switchAccount.
  ///
  /// In en, this message translates to:
  /// **'Switch account'**
  String get switchAccount;

  /// No description provided for @switchAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Switch Account'**
  String get switchAccountTitle;

  /// 전환 창의 본문. 지금 계정 주소를 넣어 무엇을 잃는지 분명히 한다
  ///
  /// In en, this message translates to:
  /// **'Sign in with another account. You will be signed out of {email}.'**
  String switchAccountBody(String email);

  /// 전환 성공 스낵바
  ///
  /// In en, this message translates to:
  /// **'Signed in as {email}'**
  String signedInAs(String email);

  /// No description provided for @alreadySignedInAsThis.
  ///
  /// In en, this message translates to:
  /// **'You are already signed in with this account.'**
  String get alreadySignedInAsThis;

  /// No description provided for @switchNeedsVerification.
  ///
  /// In en, this message translates to:
  /// **'That account\'s email is not verified yet. Check your inbox and sign in again.'**
  String get switchNeedsVerification;

  /// 기호를 넣긴 했는데 서버 허용 목록(allowedNonAlphanumericCharacters)에 없는 경우. '기호를 넣으세요'와 나누는 이유는 넣었는데 넣으라고 하면 안 되기 때문
  ///
  /// In en, this message translates to:
  /// **'That symbol can\'t be used. Try ! @ # % & * ? _ -'**
  String get unsupportedSymbol;

  /// No description provided for @recurrence.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get recurrence;

  /// No description provided for @recurrenceNone.
  ///
  /// In en, this message translates to:
  /// **'Does not repeat'**
  String get recurrenceNone;

  /// No description provided for @recurrenceDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get recurrenceDaily;

  /// No description provided for @recurrenceWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get recurrenceWeekly;

  /// No description provided for @recurrenceMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get recurrenceMonthly;

  /// No description provided for @recurrenceYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get recurrenceYearly;

  /// No description provided for @recurrenceUntil.
  ///
  /// In en, this message translates to:
  /// **'Repeat until'**
  String get recurrenceUntil;

  /// No description provided for @recurrenceNeedsDueDate.
  ///
  /// In en, this message translates to:
  /// **'A due date is required to repeat'**
  String get recurrenceNeedsDueDate;

  /// No description provided for @recurrenceNeedsWeekday.
  ///
  /// In en, this message translates to:
  /// **'Pick at least one weekday'**
  String get recurrenceNeedsWeekday;

  /// No description provided for @recurrenceMonthlyLabel.
  ///
  /// In en, this message translates to:
  /// **'Day {day} of every month'**
  String recurrenceMonthlyLabel(int day);

  /// No description provided for @recurrenceYearlyLabel.
  ///
  /// In en, this message translates to:
  /// **'Every {month}/{day}'**
  String recurrenceYearlyLabel(int month, int day);

  /// No description provided for @milestones.
  ///
  /// In en, this message translates to:
  /// **'Create milestones'**
  String get milestones;

  /// No description provided for @milestoneAnchor.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get milestoneAnchor;

  /// No description provided for @milestoneOffsets.
  ///
  /// In en, this message translates to:
  /// **'Days after'**
  String get milestoneOffsets;

  /// No description provided for @milestoneAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get milestoneAdd;

  /// No description provided for @milestoneEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add at least one day'**
  String get milestoneEmpty;

  /// No description provided for @milestoneOffsetChip.
  ///
  /// In en, this message translates to:
  /// **'D+{offset}'**
  String milestoneOffsetChip(int offset);

  /// No description provided for @periodDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get periodDay;

  /// No description provided for @periodWeek.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get periodWeek;

  /// No description provided for @periodMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get periodMonth;

  /// No description provided for @periodYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get periodYear;

  /// No description provided for @periodToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get periodToday;

  /// No description provided for @periodPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get periodPrevious;

  /// No description provided for @periodNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get periodNext;

  /// No description provided for @nothingInPeriod.
  ///
  /// In en, this message translates to:
  /// **'Nothing to show in this period'**
  String get nothingInPeriod;

  /// 새 보드 창의 대상 선택 라벨 — 전체(All)를 보는 동안에만 보인다
  ///
  /// In en, this message translates to:
  /// **'Create in'**
  String get boardTarget;

  /// 그룹 드롭다운의 첫 항목 — 내 보드와 내가 속한 모든 그룹의 보드를 함께 본다
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allBoards;

  /// No description provided for @switchGroup.
  ///
  /// In en, this message translates to:
  /// **'Switch group'**
  String get switchGroup;

  /// No description provided for @createGroup.
  ///
  /// In en, this message translates to:
  /// **'Create group'**
  String get createGroup;

  /// No description provided for @joinGroupByCode.
  ///
  /// In en, this message translates to:
  /// **'Join with code'**
  String get joinGroupByCode;

  /// AppBar 버튼의 툴팁 — 누르면 그룹 만들기·코드로 참여 메뉴가 열린다
  ///
  /// In en, this message translates to:
  /// **'Create or join group'**
  String get groupActions;

  /// 그룹 목록 구독이 실패했을 때만 나타나는 AppBar 버튼의 툴팁. 누르면 다시 구독한다
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load groups. Retry'**
  String get groupListLoadFailed;

  /// No description provided for @groupName.
  ///
  /// In en, this message translates to:
  /// **'Group Name'**
  String get groupName;

  /// No description provided for @enterGroupName.
  ///
  /// In en, this message translates to:
  /// **'Enter group name'**
  String get enterGroupName;

  /// No description provided for @join.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get join;

  /// No description provided for @inviteCode.
  ///
  /// In en, this message translates to:
  /// **'Invite Code'**
  String get inviteCode;

  /// No description provided for @enterInviteCode.
  ///
  /// In en, this message translates to:
  /// **'Enter invite code'**
  String get enterInviteCode;

  /// No description provided for @invalidOrExpiredInviteCode.
  ///
  /// In en, this message translates to:
  /// **'This code is invalid or has expired.'**
  String get invalidOrExpiredInviteCode;

  /// No description provided for @manageMembers.
  ///
  /// In en, this message translates to:
  /// **'Manage members'**
  String get manageMembers;

  /// No description provided for @groupMembersTitle.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get groupMembersTitle;

  /// No description provided for @roleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get roleAdmin;

  /// No description provided for @roleEditor.
  ///
  /// In en, this message translates to:
  /// **'Editor'**
  String get roleEditor;

  /// No description provided for @roleViewer.
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get roleViewer;

  /// No description provided for @ownerBadge.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get ownerBadge;

  /// No description provided for @removeMemberAction.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeMemberAction;

  /// No description provided for @leaveGroupAction.
  ///
  /// In en, this message translates to:
  /// **'Leave group'**
  String get leaveGroupAction;

  /// No description provided for @inviteCodesSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Invite codes'**
  String get inviteCodesSectionTitle;

  /// No description provided for @inviteAsEditor.
  ///
  /// In en, this message translates to:
  /// **'Invite as editor'**
  String get inviteAsEditor;

  /// No description provided for @inviteAsViewer.
  ///
  /// In en, this message translates to:
  /// **'Invite as viewer'**
  String get inviteAsViewer;

  /// No description provided for @revokeInviteCode.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get revokeInviteCode;

  /// No description provided for @codeCopied.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get codeCopied;

  /// No description provided for @copyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get copyCode;

  /// No description provided for @inviteCodeExpiresOn.
  ///
  /// In en, this message translates to:
  /// **'Expires {date}'**
  String inviteCodeExpiresOn(String date);

  /// No description provided for @inviteCodeUsesLeft.
  ///
  /// In en, this message translates to:
  /// **'{remaining} of {max} uses left'**
  String inviteCodeUsesLeft(int remaining, int max);

  /// No description provided for @inviteCodeRevokedLabel.
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get inviteCodeRevokedLabel;

  /// No description provided for @noActiveInviteCode.
  ///
  /// In en, this message translates to:
  /// **'No active invite code yet'**
  String get noActiveInviteCode;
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
      <String>['en', 'ko'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ko':
      return AppLocalizationsKo();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
