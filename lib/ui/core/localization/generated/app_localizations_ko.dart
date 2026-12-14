// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => '칸반 캘린더';

  @override
  String get cancel => '취소';

  @override
  String get close => '닫기';

  @override
  String get save => '저장';

  @override
  String get create => '만들기';

  @override
  String get delete => '삭제';

  @override
  String get edit => '수정';

  @override
  String get add => '추가';

  @override
  String get change => '변경';

  @override
  String get clear => '지우기';

  @override
  String get retry => '다시 시도';

  @override
  String get undo => '실행 취소';

  @override
  String get today => '오늘';

  @override
  String get notSet => '없음';

  @override
  String get noTasks => '태스크 없음';

  @override
  String get myBoards => '내 보드';

  @override
  String get calendar => '달력';

  @override
  String get boards => '보드';

  @override
  String get newBoard => '새 보드';

  @override
  String get boardName => '보드 이름';

  @override
  String get enterBoardName => '보드 이름을 입력하세요';

  @override
  String get editBoard => '보드 수정';

  @override
  String get color => '색';

  @override
  String get boardVisibility => '공개범위';

  @override
  String get deleteBoard => '보드 삭제';

  @override
  String deleteBoardConfirm(String name) {
    return '\"$name\" 보드를 삭제할까요?';
  }

  @override
  String deleteBoardTaskLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '태스크 $count개도 함께 삭제됩니다.',
      zero: '',
    );
    return '$_temp0';
  }

  @override
  String get allTasksAlsoDeleted => '이 보드의 태스크도 모두 삭제됩니다.';

  @override
  String get errorLoadingBoards => '보드를 불러오지 못했습니다';

  @override
  String get noBoardsYet => '아직 보드가 없습니다';

  @override
  String get createFirstBoard => '첫 보드를 만들어 시작하세요';

  @override
  String createdAgo(String time) {
    return '$time 생성';
  }

  @override
  String get addTask => '태스크 추가';

  @override
  String get editTask => '태스크 수정';

  @override
  String get viewTask => '태스크 보기';

  @override
  String get viewerReadOnlyNotice => '보기 전용입니다 — 편집하려면 편집자 이상 권한이 필요해요';

  @override
  String get errorLoadingTasks => '태스크를 불러오지 못했습니다';

  @override
  String get dropHere => '여기에 놓기';

  @override
  String get dropHereToDelete => '여기에 놓으면 삭제됩니다';

  @override
  String get noTasksInRange => '선택한 기간에 태스크가 없습니다';

  @override
  String get clearFilter => '필터 지우기';

  @override
  String get taskDeleted => '태스크를 삭제했습니다';

  @override
  String get dateRange => '기간';

  @override
  String taskCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '태스크 $count개',
    );
    return '$_temp0';
  }

  @override
  String get errorLoadingCalendar => '달력을 불러오지 못했습니다';

  @override
  String tasksInView(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '이 화면에 태스크 $count개',
    );
    return '$_temp0';
  }

  @override
  String get viewModeDay => '일';

  @override
  String get viewModeWeek => '주';

  @override
  String get viewModeMonth => '월';

  @override
  String get viewMode => '보기 방식';

  @override
  String unscheduledCount(int count) {
    return '날짜 미지정 ($count)';
  }

  @override
  String moreCount(int count) {
    return '+$count개 더';
  }

  @override
  String get showMore => '더보기...';

  @override
  String get taskTitle => '제목';

  @override
  String get enterTaskTitle => '태스크 제목을 입력하세요';

  @override
  String get description => '설명';

  @override
  String get enterTaskDescription => '태스크 설명을 입력하세요';

  @override
  String get status => '상태';

  @override
  String get board => '보드';

  @override
  String get startDate => '시작일';

  @override
  String get dueDate => '마감일';

  @override
  String get dueBeforeStart => '마감일은 시작일보다 앞설 수 없습니다';

  @override
  String get more => '더보기';

  @override
  String get logout => '로그아웃';

  @override
  String get changePassword => '비밀번호 변경';

  @override
  String get changePasswordTitle => '비밀번호 변경';

  @override
  String get deleteAccount => '계정 탈퇴';

  @override
  String get deleteAccountTitle => '계정 탈퇴';

  @override
  String get deleteAccountWarning =>
      '계정과 모든 보드, 모든 태스크가 영구히 삭제됩니다. 되돌릴 수 없습니다.';

  @override
  String get enterPasswordToConfirm => '확인을 위해 비밀번호를 입력하세요.';

  @override
  String get password => '비밀번호';

  @override
  String get pleaseEnterPasswordDot => '비밀번호를 입력하세요.';

  @override
  String get incorrectPasswordDot => '비밀번호가 틀렸습니다.';

  @override
  String blockedByGroupOwnershipDot(String groupNames) {
    return '소유한 그룹($groupNames)에 다른 멤버가 남아 있어 탈퇴할 수 없습니다. 그룹 관리 화면에서 다른 멤버를 모두 내보내면 탈퇴할 수 있습니다.';
  }

  @override
  String get currentPassword => '현재 비밀번호';

  @override
  String get newPassword => '새 비밀번호';

  @override
  String get confirmNewPassword => '새 비밀번호 확인';

  @override
  String get pleaseEnterCurrentPassword => '현재 비밀번호를 입력하세요';

  @override
  String get passwordsDoNotMatch => '비밀번호가 일치하지 않습니다';

  @override
  String get passwordChanged => '비밀번호를 변경했습니다.';

  @override
  String get currentPasswordIncorrect => '현재 비밀번호가 틀렸습니다.';

  @override
  String get serverRejectedPassword => '서버가 이 비밀번호를 거절했습니다. 다른 것을 써 보세요.';

  @override
  String get pleaseEnterNewPassword => '새 비밀번호를 입력하세요';

  @override
  String useAtLeastChars(int count) {
    return '$count자 이상이어야 합니다';
  }

  @override
  String get includeLowercase => '영문 소문자를 하나 이상 넣으세요';

  @override
  String get includeNumber => '숫자를 하나 이상 넣으세요';

  @override
  String get includeSymbol => '기호를 하나 이상 넣으세요 (예: ! @ #)';

  @override
  String get email => '이메일';

  @override
  String get enterYourEmail => '이메일을 입력하세요';

  @override
  String get enterYourPassword => '비밀번호를 입력하세요';

  @override
  String get pleaseEnterEmail => '이메일을 입력하세요';

  @override
  String get pleaseEnterValidEmail => '올바른 이메일을 입력하세요';

  @override
  String get pleaseEnterPassword => '비밀번호를 입력하세요';

  @override
  String get invalidEmailOrPassword => '이메일 또는 비밀번호가 올바르지 않습니다';

  @override
  String get emailAlreadyRegistered => '이미 가입된 이메일입니다';

  @override
  String get invalidEmailFormat => '이메일 형식이 올바르지 않습니다';

  @override
  String get passwordTooWeak => '비밀번호가 너무 약합니다';

  @override
  String get passwordResetSent => '비밀번호 재설정 메일을 보냈습니다.';

  @override
  String get resetPassword => '비밀번호를 잊으셨나요?';

  @override
  String get login => '로그인';

  @override
  String get createAccount => '계정 만들기';

  @override
  String get alreadyHaveAccount => '이미 계정이 있으신가요? 로그인';

  @override
  String get dontHaveAccount => '계정이 없으신가요? 만들기';

  @override
  String get verifyYourEmail => '이메일을 인증하세요';

  @override
  String get verificationSentBody => '인증 메일을 보냈습니다.';

  @override
  String get clickLinkThenTap => '메일의 인증 링크를 누른 뒤, 아래 버튼을 눌러 계속하세요.';

  @override
  String get resendEmail => '메일 다시 보내기';

  @override
  String get iveVerified => '인증했습니다';

  @override
  String get emailNotVerifiedYet => '아직 인증되지 않았습니다. 받은 편지함을 확인하세요.';

  @override
  String get verificationEmailSent => '인증 메일을 보냈습니다!';

  @override
  String get errorPermissionDenied => '이 작업을 할 권한이 없습니다.';

  @override
  String get errorUnauthenticated => '세션이 만료되었습니다. 다시 로그인하세요.';

  @override
  String get errorEmailNotVerified => '먼저 이메일을 인증하세요. 받은 편지함을 확인하세요.';

  @override
  String get errorNetworkUnavailable => '네트워크에 연결할 수 없습니다. 연결을 확인하세요.';

  @override
  String get errorNotFound => '해당 항목이 더 이상 존재하지 않습니다.';

  @override
  String get errorTooManyRequests => '시도가 너무 잦습니다. 잠시 후 다시 시도하세요.';

  @override
  String get pageNotFound => '페이지를 찾을 수 없습니다';

  @override
  String get pageNotFoundBody => '주소가 잘못되었거나 페이지가 옮겨졌을 수 있습니다.';

  @override
  String get goToMyBoards => '내 보드로 가기';

  @override
  String get errorUnexpected => '문제가 발생했습니다.';

  @override
  String get lightMode => '라이트 모드';

  @override
  String get darkMode => '다크 모드';

  @override
  String get switchToKorean => '한국어로 전환';

  @override
  String get switchToEnglish => 'Switch to English';

  @override
  String get statusBacklog => '백로그';

  @override
  String get statusReady => '준비';

  @override
  String get statusInProgress => '진행 중';

  @override
  String get statusInReview => '리뷰 중';

  @override
  String get statusDone => '완료';

  @override
  String get statusFix => '수정';

  @override
  String dayCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count일',
    );
    return '$_temp0';
  }

  @override
  String get previousDay => '이전 날';

  @override
  String get previousWeek => '이전 주';

  @override
  String get previousMonth => '이전 달';

  @override
  String get nextDay => '다음 날';

  @override
  String get nextWeek => '다음 주';

  @override
  String get nextMonth => '다음 달';

  @override
  String get settings => '설정';

  @override
  String get switchAccount => '다른 계정으로 로그인';

  @override
  String get switchAccountTitle => '다른 계정으로 로그인';

  @override
  String switchAccountBody(String email) {
    return '다른 계정으로 로그인합니다. $email 계정에서는 로그아웃됩니다.';
  }

  @override
  String signedInAs(String email) {
    return '$email 계정으로 로그인했습니다';
  }

  @override
  String get alreadySignedInAsThis => '이미 이 계정으로 로그인되어 있습니다.';

  @override
  String get switchNeedsVerification =>
      '그 계정은 아직 이메일 인증이 끝나지 않았습니다. 메일함을 확인한 뒤 다시 로그인하세요.';

  @override
  String get unsupportedSymbol => '쓸 수 없는 기호입니다. ! @ # % & * ? _ - 등을 쓰세요';

  @override
  String get recurrence => '반복';

  @override
  String get recurrenceNone => '반복 안 함';

  @override
  String get recurrenceDaily => '매일';

  @override
  String get recurrenceWeekly => '매주';

  @override
  String get recurrenceMonthly => '매월';

  @override
  String get recurrenceYearly => '매년';

  @override
  String get recurrenceUntil => '반복 종료일';

  @override
  String get recurrenceNeedsDueDate => '반복하려면 마감일이 필요합니다';

  @override
  String get recurrenceNeedsWeekday => '요일을 하나 이상 고르세요';

  @override
  String recurrenceMonthlyLabel(int day) {
    return '매월 $day일';
  }

  @override
  String recurrenceYearlyLabel(int month, int day) {
    return '매년 $month월 $day일';
  }

  @override
  String get milestones => '기념일 만들기';

  @override
  String get milestoneAnchor => '기준일';

  @override
  String get milestoneOffsets => '며칠 뒤';

  @override
  String get milestoneAdd => '추가';

  @override
  String get milestoneEmpty => '날짜를 하나 이상 더하세요';

  @override
  String milestoneOffsetChip(int offset) {
    return 'D+$offset';
  }

  @override
  String get periodDay => '일';

  @override
  String get periodWeek => '주';

  @override
  String get periodMonth => '월';

  @override
  String get periodYear => '년';

  @override
  String get periodToday => '오늘';

  @override
  String get periodPrevious => '이전';

  @override
  String get periodNext => '다음';

  @override
  String get nothingInPeriod => '이 기간에는 표시할 태스크가 없습니다';

  @override
  String get boardTarget => '만들 위치';

  @override
  String get allBoards => '전체';

  @override
  String get switchGroup => '그룹 전환';

  @override
  String get createGroup => '그룹 만들기';

  @override
  String get joinGroupByCode => '코드로 참여';

  @override
  String get groupActions => '그룹 만들기·참여';

  @override
  String get groupListLoadFailed => '그룹 목록을 불러오지 못했습니다. 다시 시도';

  @override
  String get groupName => '그룹 이름';

  @override
  String get enterGroupName => '그룹 이름을 입력하세요';

  @override
  String get join => '참여';

  @override
  String get inviteCode => '초대 코드';

  @override
  String get enterInviteCode => '초대 코드를 입력하세요';

  @override
  String get invalidOrExpiredInviteCode => '유효하지 않거나 만료된 코드입니다.';

  @override
  String get manageMembers => '멤버 관리';

  @override
  String get groupMembersTitle => '멤버';

  @override
  String get roleAdmin => '관리자';

  @override
  String get roleEditor => '편집자';

  @override
  String get roleViewer => '뷰어';

  @override
  String get ownerBadge => '소유자';

  @override
  String get removeMemberAction => '추방';

  @override
  String get leaveGroupAction => '그룹 나가기';

  @override
  String get inviteCodesSectionTitle => '초대 코드';

  @override
  String get inviteAsEditor => '편집자로 초대';

  @override
  String get inviteAsViewer => '뷰어로 초대';

  @override
  String get revokeInviteCode => '폐기';

  @override
  String get codeCopied => '코드를 복사했습니다';

  @override
  String get copyCode => '코드 복사';

  @override
  String inviteCodeExpiresOn(String date) {
    return '$date에 만료';
  }

  @override
  String inviteCodeUsesLeft(int remaining, int max) {
    return '$max회 중 $remaining회 남음';
  }

  @override
  String get inviteCodeRevokedLabel => '폐기됨';

  @override
  String get noActiveInviteCode => '아직 활성 초대 코드가 없습니다';
}
