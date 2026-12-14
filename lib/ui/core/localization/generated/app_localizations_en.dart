// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Kanban Calendar';

  @override
  String get cancel => 'Cancel';

  @override
  String get close => 'Close';

  @override
  String get save => 'Save';

  @override
  String get create => 'Create';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get add => 'Add';

  @override
  String get change => 'Change';

  @override
  String get clear => 'Clear';

  @override
  String get retry => 'Retry';

  @override
  String get undo => 'Undo';

  @override
  String get today => 'Today';

  @override
  String get notSet => 'Not set';

  @override
  String get noTasks => 'No tasks';

  @override
  String get myBoards => 'My Boards';

  @override
  String get calendar => 'Calendar';

  @override
  String get boards => 'Boards';

  @override
  String get newBoard => 'New Board';

  @override
  String get boardName => 'Board Name';

  @override
  String get enterBoardName => 'Enter board name';

  @override
  String get editBoard => 'Edit Board';

  @override
  String get color => 'Color';

  @override
  String get boardVisibility => 'Visibility';

  @override
  String get deleteBoard => 'Delete Board';

  @override
  String deleteBoardConfirm(String name) {
    return 'Are you sure you want to delete \"$name\"?';
  }

  @override
  String deleteBoardTaskLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks will also be deleted.',
      one: '1 task will also be deleted.',
      zero: '',
    );
    return '$_temp0';
  }

  @override
  String get allTasksAlsoDeleted =>
      'All tasks in this board will also be deleted.';

  @override
  String get errorLoadingBoards => 'Error loading boards';

  @override
  String get noBoardsYet => 'No boards yet';

  @override
  String get createFirstBoard => 'Create your first board to get started';

  @override
  String createdAgo(String time) {
    return 'Created $time';
  }

  @override
  String get addTask => 'Add Task';

  @override
  String get editTask => 'Edit Task';

  @override
  String get viewTask => 'View Task';

  @override
  String get viewerReadOnlyNotice =>
      'View only — editor access or higher is required to make changes';

  @override
  String get errorLoadingTasks => 'Error loading tasks';

  @override
  String get dropHere => 'Drop here';

  @override
  String get dropHereToDelete => 'Drop here to delete';

  @override
  String get noTasksInRange => 'No tasks in the selected date range';

  @override
  String get clearFilter => 'Clear filter';

  @override
  String get taskDeleted => 'Task deleted';

  @override
  String get dateRange => 'Date range';

  @override
  String taskCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks',
      one: '1 task',
    );
    return '$_temp0';
  }

  @override
  String get errorLoadingCalendar => 'Error loading calendar';

  @override
  String tasksInView(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks in view',
      one: '1 task in view',
    );
    return '$_temp0';
  }

  @override
  String get viewModeDay => 'Day';

  @override
  String get viewModeWeek => 'Week';

  @override
  String get viewModeMonth => 'Month';

  @override
  String get viewMode => 'View mode';

  @override
  String unscheduledCount(int count) {
    return 'Unscheduled ($count)';
  }

  @override
  String moreCount(int count) {
    return '+$count more';
  }

  @override
  String get showMore => 'more...';

  @override
  String get taskTitle => 'Title';

  @override
  String get enterTaskTitle => 'Enter task title';

  @override
  String get description => 'Description';

  @override
  String get enterTaskDescription => 'Enter task description';

  @override
  String get status => 'Status';

  @override
  String get board => 'Board';

  @override
  String get startDate => 'Start date';

  @override
  String get dueDate => 'Due date';

  @override
  String get dueBeforeStart => 'Due date must not be before the start date';

  @override
  String get more => 'More';

  @override
  String get logout => 'Logout';

  @override
  String get changePassword => 'Change password';

  @override
  String get changePasswordTitle => 'Change Password';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountTitle => 'Delete Account';

  @override
  String get deleteAccountWarning =>
      'This permanently deletes your account, all your boards, and all your tasks. This cannot be undone.';

  @override
  String get enterPasswordToConfirm => 'Enter your password to confirm.';

  @override
  String get password => 'Password';

  @override
  String get pleaseEnterPasswordDot => 'Please enter your password.';

  @override
  String get incorrectPasswordDot => 'Incorrect password.';

  @override
  String blockedByGroupOwnershipDot(String groupNames) {
    return 'You cannot delete your account while you own a group with other members ($groupNames). Remove all other members from the group management screen first.';
  }

  @override
  String get currentPassword => 'Current password';

  @override
  String get newPassword => 'New password';

  @override
  String get confirmNewPassword => 'Confirm new password';

  @override
  String get pleaseEnterCurrentPassword => 'Please enter your current password';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match';

  @override
  String get passwordChanged => 'Password changed.';

  @override
  String get currentPasswordIncorrect => 'Current password is incorrect.';

  @override
  String get serverRejectedPassword =>
      'The server rejected that password. Try a different one.';

  @override
  String get pleaseEnterNewPassword => 'Please enter a new password';

  @override
  String useAtLeastChars(int count) {
    return 'Use at least $count characters';
  }

  @override
  String get includeLowercase => 'Include at least one lowercase letter';

  @override
  String get includeNumber => 'Include at least one number';

  @override
  String get includeSymbol => 'Include at least one symbol (e.g. ! @ #)';

  @override
  String get email => 'Email';

  @override
  String get enterYourEmail => 'Enter your email';

  @override
  String get enterYourPassword => 'Enter your password';

  @override
  String get pleaseEnterEmail => 'Please enter your email';

  @override
  String get pleaseEnterValidEmail => 'Please enter a valid email';

  @override
  String get pleaseEnterPassword => 'Please enter your password';

  @override
  String get invalidEmailOrPassword => 'Invalid email or password';

  @override
  String get emailAlreadyRegistered => 'This email is already registered';

  @override
  String get invalidEmailFormat => 'Invalid email format';

  @override
  String get passwordTooWeak => 'Password is too weak';

  @override
  String get passwordResetSent => 'Password reset email sent.';

  @override
  String get resetPassword => 'Reset Password?';

  @override
  String get login => 'Login';

  @override
  String get createAccount => 'Create Account';

  @override
  String get alreadyHaveAccount => 'Already have an account? Login';

  @override
  String get dontHaveAccount => 'Don\'t have an account? Create one';

  @override
  String get verifyYourEmail => 'Verify Your Email';

  @override
  String get verificationSentBody =>
      'We sent a verification email to your inbox.';

  @override
  String get clickLinkThenTap =>
      'Please click the verification link in the email, then tap the button below to continue.';

  @override
  String get resendEmail => 'Resend Email';

  @override
  String get iveVerified => 'I\'ve Verified';

  @override
  String get emailNotVerifiedYet =>
      'Email not verified yet. Please check your inbox.';

  @override
  String get verificationEmailSent => 'Verification email sent!';

  @override
  String get errorPermissionDenied => 'You do not have permission to do that.';

  @override
  String get errorUnauthenticated =>
      'Your session has expired. Please sign in again.';

  @override
  String get errorEmailNotVerified =>
      'Please verify your email first. Check your inbox.';

  @override
  String get errorNetworkUnavailable =>
      'Cannot reach the network. Check your connection.';

  @override
  String get errorNotFound => 'That item no longer exists.';

  @override
  String get errorTooManyRequests =>
      'Too many attempts. Please wait a moment and try again.';

  @override
  String get pageNotFound => 'Page not found';

  @override
  String get pageNotFoundBody =>
      'The address may be wrong, or the page may have moved.';

  @override
  String get goToMyBoards => 'Go to my boards';

  @override
  String get errorUnexpected => 'Something went wrong.';

  @override
  String get lightMode => 'Light mode';

  @override
  String get darkMode => 'Dark mode';

  @override
  String get switchToKorean => '한국어로 전환';

  @override
  String get switchToEnglish => 'Switch to English';

  @override
  String get statusBacklog => 'Backlog';

  @override
  String get statusReady => 'Ready';

  @override
  String get statusInProgress => 'In Progress';

  @override
  String get statusInReview => 'In Review';

  @override
  String get statusDone => 'Done';

  @override
  String get statusFix => 'Fix';

  @override
  String dayCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get previousDay => 'Previous day';

  @override
  String get previousWeek => 'Previous week';

  @override
  String get previousMonth => 'Previous month';

  @override
  String get nextDay => 'Next day';

  @override
  String get nextWeek => 'Next week';

  @override
  String get nextMonth => 'Next month';

  @override
  String get settings => 'Settings';

  @override
  String get switchAccount => 'Switch account';

  @override
  String get switchAccountTitle => 'Switch Account';

  @override
  String switchAccountBody(String email) {
    return 'Sign in with another account. You will be signed out of $email.';
  }

  @override
  String signedInAs(String email) {
    return 'Signed in as $email';
  }

  @override
  String get alreadySignedInAsThis =>
      'You are already signed in with this account.';

  @override
  String get switchNeedsVerification =>
      'That account\'s email is not verified yet. Check your inbox and sign in again.';

  @override
  String get unsupportedSymbol =>
      'That symbol can\'t be used. Try ! @ # % & * ? _ -';

  @override
  String get recurrence => 'Repeat';

  @override
  String get recurrenceNone => 'Does not repeat';

  @override
  String get recurrenceDaily => 'Daily';

  @override
  String get recurrenceWeekly => 'Weekly';

  @override
  String get recurrenceMonthly => 'Monthly';

  @override
  String get recurrenceYearly => 'Yearly';

  @override
  String get recurrenceUntil => 'Repeat until';

  @override
  String get recurrenceNeedsDueDate => 'A due date is required to repeat';

  @override
  String get recurrenceNeedsWeekday => 'Pick at least one weekday';

  @override
  String recurrenceMonthlyLabel(int day) {
    return 'Day $day of every month';
  }

  @override
  String recurrenceYearlyLabel(int month, int day) {
    return 'Every $month/$day';
  }

  @override
  String get milestones => 'Create milestones';

  @override
  String get milestoneAnchor => 'Start date';

  @override
  String get milestoneOffsets => 'Days after';

  @override
  String get milestoneAdd => 'Add';

  @override
  String get milestoneEmpty => 'Add at least one day';

  @override
  String milestoneOffsetChip(int offset) {
    return 'D+$offset';
  }

  @override
  String get periodDay => 'Day';

  @override
  String get periodWeek => 'Week';

  @override
  String get periodMonth => 'Month';

  @override
  String get periodYear => 'Year';

  @override
  String get periodToday => 'Today';

  @override
  String get periodPrevious => 'Previous';

  @override
  String get periodNext => 'Next';

  @override
  String get nothingInPeriod => 'Nothing to show in this period';

  @override
  String get boardTarget => 'Create in';

  @override
  String get allBoards => 'All';

  @override
  String get switchGroup => 'Switch group';

  @override
  String get createGroup => 'Create group';

  @override
  String get joinGroupByCode => 'Join with code';

  @override
  String get groupActions => 'Create or join group';

  @override
  String get groupListLoadFailed => 'Couldn\'t load groups. Retry';

  @override
  String get groupName => 'Group Name';

  @override
  String get enterGroupName => 'Enter group name';

  @override
  String get join => 'Join';

  @override
  String get inviteCode => 'Invite Code';

  @override
  String get enterInviteCode => 'Enter invite code';

  @override
  String get invalidOrExpiredInviteCode =>
      'This code is invalid or has expired.';

  @override
  String get manageMembers => 'Manage members';

  @override
  String get groupMembersTitle => 'Members';

  @override
  String get roleAdmin => 'Admin';

  @override
  String get roleEditor => 'Editor';

  @override
  String get roleViewer => 'Viewer';

  @override
  String get ownerBadge => 'Owner';

  @override
  String get removeMemberAction => 'Remove';

  @override
  String get leaveGroupAction => 'Leave group';

  @override
  String get inviteCodesSectionTitle => 'Invite codes';

  @override
  String get inviteAsEditor => 'Invite as editor';

  @override
  String get inviteAsViewer => 'Invite as viewer';

  @override
  String get revokeInviteCode => 'Revoke';

  @override
  String get codeCopied => 'Code copied';

  @override
  String get copyCode => 'Copy code';

  @override
  String inviteCodeExpiresOn(String date) {
    return 'Expires $date';
  }

  @override
  String inviteCodeUsesLeft(int remaining, int max) {
    return '$remaining of $max uses left';
  }

  @override
  String get inviteCodeRevokedLabel => 'Revoked';

  @override
  String get noActiveInviteCode => 'No active invite code yet';
}
