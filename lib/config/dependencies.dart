import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../data/repositories/auth/auth_repository.dart';
import '../data/repositories/auth/auth_repository_firebase.dart';
import '../data/repositories/auth/auth_repository_memory.dart';
import '../data/repositories/board/board_repository.dart';
import '../data/repositories/board/board_repository_firebase.dart';
import '../data/repositories/board/board_repository_memory.dart';
import '../data/repositories/group/group_repository.dart';
import '../data/repositories/group/group_repository_firebase.dart';
import '../data/repositories/group/group_repository_memory.dart';
import '../data/repositories/group/invite_repository.dart';
import '../data/repositories/group/invite_repository_firebase.dart';
import '../data/repositories/group/invite_repository_memory.dart';
import '../data/repositories/history/task_history_repository.dart';
import '../data/repositories/history/task_history_repository_firebase.dart';
import '../data/repositories/history/task_history_repository_memory.dart';
import '../data/repositories/settings/settings_repository.dart';
import '../data/repositories/settings/settings_repository_local.dart';
import '../data/repositories/task/task_repository.dart';
import '../data/repositories/task/task_repository_firebase.dart';
import '../data/repositories/task/task_repository_memory.dart';
import '../data/services/firebase_auth_service.dart';
import '../data/services/firestore_service.dart';
import '../data/services/local/local_data_service.dart';
import '../data/services/shared_preferences_service.dart';
import '../domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import '../domain/use_cases/calendar/calendar_rows_use_case.dart';
import '../domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import '../domain/use_cases/calendar/year_density_use_case.dart';
import '../domain/use_cases/group/delete_group_with_content_use_case.dart';
import '../domain/use_cases/group/join_group_use_case.dart';
import '../domain/use_cases/group/set_board_visibility_use_case.dart';
import '../domain/use_cases/task/advance_recurring_tasks_use_case.dart';
import '../domain/use_cases/task/milestone_tasks_use_case.dart';
import '../domain/use_cases/task/visible_tasks_use_case.dart';
import '../ui/group/view_models/group_viewmodel.dart';
import '../ui/settings/view_models/locale_viewmodel.dart';
import '../ui/settings/view_models/period_scope_viewmodel.dart';
import '../ui/settings/view_models/theme_viewmodel.dart';

/// Firebase에 연결하는 의존성 목록.
///
/// 공식 구조의 유일한 DI 지점이다. 위젯 트리 어디에서도 `new`로 Repository를
/// 만들지 않는다 — 여기 한 곳만 바꾸면 전체 배선이 바뀌고, 그게 테스트에서
/// 가짜를 끼우는 방법이기도 하다.
///
/// compass_app은 이 자리를 인자 없는 top-level getter로 둔다. 여기서 함수로
/// 둔 이유는 하나뿐이다: Service 둘은 생성자에서 `FirebaseFirestore.instance`·
/// `FirebaseAuth.instance`를 집으므로, 초기화된 Firebase 앱이 없는 테스트에서
/// 이 목록을 풀면 `[core/no-app]`으로 죽는다. 두 Service만 주입 가능하게 열어
/// 두면 테스트가 가짜 SDK를 끼운 뒤 **그래프 전체**가 실제로 풀리는지를
/// 확인할 수 있다 — 앞선 Task에서 `CalendarRowsUseCase`가 목록에서 빠졌는데도
/// 아무 테스트도 빨개지지 않았던 구멍이 이것으로 닫힌다.
///
/// 운영 코드는 인자를 넘기지 않는다 — `providersFirebase()`를 그냥 부른다.
/// [sharedPreferencesService]만 선택 인자가 아니다 —
/// `SharedPreferences.getInstance()`가 비동기라 여기서 늦게 만들 수 없다.
/// `main()`이 한 번 기다려 넘긴다.
List<SingleChildWidget> providersFirebase({
  required SharedPreferencesService sharedPreferencesService,
  FirestoreService? firestoreService,
  FirebaseAuthService? firebaseAuthService,
}) =>
    [
      // Services — SDK 래퍼. 상태 없음.
      Provider(create: (_) => firestoreService ?? FirestoreService()),
      Provider(create: (_) => firebaseAuthService ?? FirebaseAuthService()),

      // Repositories — 데이터의 단일 진실. 소비자가 읽는 것은 추상 타입이고,
      // 어느 구현을 끼울지 고르는 자리는 여기 한 곳이다.
      ChangeNotifierProvider<AuthRepository>(
        create: (context) => AuthRepositoryFirebase(
          authService: context.read(),
          firestoreService: context.read(),
        ),
      ),
      Provider<TaskRepository>(
        create: (context) =>
            TaskRepositoryFirebase(firestoreService: context.read()),
      ),
      Provider<BoardRepository>(
        create: (context) =>
            BoardRepositoryFirebase(firestoreService: context.read()),
      ),
      Provider<TaskHistoryRepository>(
        create: (context) =>
            TaskHistoryRepositoryFirebase(firestoreService: context.read()),
      ),
      // `groups`·`groups/*/members`를 지키는 규칙이 들어온 뒤로 등록한다
      // (Plan 03 Task 3). 그 전까지는 규칙 없는 컬렉션을 운영 빌드가
      // 쿼리하게 되므로 데모 배선에만 뒀었다.
      Provider<GroupRepository>(
        create: (context) =>
            GroupRepositoryFirebase(firestoreService: context.read()),
      ),
      // `inviteCodes`를 지키는 규칙이 들어온 뒤로 등록한다(Plan 03
      // Task 4) — 위 GroupRepository와 같은 이유다.
      Provider<InviteRepository>(
        create: (context) =>
            InviteRepositoryFirebase(firestoreService: context.read()),
      ),

      ..._sharedProviders(sharedPreferencesService),
    ];

/// Firebase 없이 메모리에만 사는 의존성 목록. **데모 빌드가 쓴다.**
///
/// `lib/main_demo.dart`가 이것을 쓰고, `lib/main.dart`는 위의
/// [providersFirebase]를 쓴다. compass_app의 `providersRemote`/`providersLocal`
/// 과 같은 모양이다 — 차이는 **구현을 고르는 이 목록 하나뿐**이고, 화면도
/// ViewModel도 라우터도 UseCase도 그대로다.
///
/// 그게 Repository를 추상 타입으로 둔 이유다. 이 함수가 존재할 수 있다는
/// 사실이 그 추상화가 장식이 아니라는 증거다.
///
/// 초기 데이터는 [LocalDataService]가 번들의 JSON에서 읽는다. **영속하지
/// 않는다** — 새로고침하면 그 JSON으로 돌아가므로, 누가 데모를 어지럽혀도
/// 다음 방문자는 항상 같은 상태를 본다.
List<SingleChildWidget> providersLocal({
  required SharedPreferencesService sharedPreferencesService,
  LocalDataService? localDataService,
}) {
  final local = localDataService ??
      LocalDataService(ownerId: AuthRepositoryMemory.defaultUserId);

  return [
    // Service — asset을 읽는 일은 Repository가 아니라 여기의 몫이다.
    Provider.value(value: local),

    ChangeNotifierProvider<AuthRepository>(
      create: (_) => AuthRepositoryMemory(),
    ),
    Provider<TaskRepository>(
      create: (context) => TaskRepositoryMemory(localDataService: local),
    ),
    Provider<BoardRepository>(
      create: (context) => BoardRepositoryMemory(localDataService: local),
    ),
    // 데모 빌드는 영속하지 않는 메모리 구현을 쓴다 — 위 TaskRepository와
    // 같은 이유다.
    Provider<TaskHistoryRepository>(
      create: (_) => TaskHistoryRepositoryMemory(),
    ),
    // 데모 빌드는 영속하지 않는 메모리 구현을 쓴다 — 위 TaskRepository와
    // 같은 이유다.
    //
    // **`local`을 `InviteRepositoryMemory`와 나눠 가진다.** 둘이 같은
    // `LocalDataService` 인스턴스를 받아야 "코드로 참여"가 만든 멤버
    // 문서를 이 Repository의 `watchMyGroups`/`watchMembers`가 실제로 본다
    // — 두 Repository가 서로를 import할 수 없는 대신(`LocalDataService`의
    // 클래스 dartdoc 참고) 공유 Service 하나로 같은 상태를 보는 자리다.
    Provider<GroupRepository>(
      create: (_) => GroupRepositoryMemory(localDataService: local),
    ),
    // 위 GroupRepository와 **같은 `local` 인스턴스**를 받는다 — 이것이
    // 데모 빌드에서 "코드로 참여하면 아무 일도 안 일어난다"는 구멍을
    // 메우는 한 줄이다(`InviteRepositoryMemory.join`의 dartdoc 참고).
    Provider<InviteRepository>(
      create: (_) => InviteRepositoryMemory(localDataService: local),
    ),

    ..._sharedProviders(sharedPreferencesService),
  ];
}

/// 두 배선이 **똑같이** 쓰는 것들.
///
/// compass_app의 `_sharedProviders`와 같은 자리다. 목록을 둘로 나누면 공통
/// 항목을 양쪽에 복사하게 되고, 하나를 고치고 다른 쪽을 잊는 길이 열린다 —
/// 실제로 데모 배선을 더하면서 다섯 개가 그렇게 복사돼 있었다.
///
/// 여기 있는 것들의 공통점은 **데이터가 어디서 오는지 모른다**는 것이다.
/// UseCase는 추상 Repository만 보고, 테마는 기기 설정이라 백엔드와 무관하다.
List<SingleChildWidget> _sharedProviders(
  SharedPreferencesService sharedPreferencesService,
) =>
    [
      Provider.value(value: sharedPreferencesService),

      // 기기에 남는 설정. 계정이 아니라 기기에 묶이므로 두 배선이 같은 것을
      // 쓴다.
      Provider<SettingsRepository>(
        create: (context) => SettingsRepositoryLocal(
          preferences: context.read(),
        ),
      ),

      // UseCases — compass_app처럼 lazy다: 그 화면에 들어가지 않으면 만들
      // 이유가 없다.
      Provider(create: (_) => const VisibleTasksUseCase(), lazy: true),
      Provider(create: (_) => const CalendarRowsUseCase(), lazy: true),
      Provider(create: (_) => const RecurrenceGhostsUseCase(), lazy: true),
      Provider(create: (_) => const YearDensityUseCase(), lazy: true),
      Provider(
        create: (context) => DeleteBoardWithTasksUseCase(
          boardRepository: context.read(),
          taskRepository: context.read(),
          historyRepository: context.read(),
        ),
        lazy: true,
      ),
      Provider(
        create: (context) => AdvanceRecurringTasksUseCase(
          taskRepository: context.read(),
          historyRepository: context.read(),
        ),
        lazy: true,
      ),
      Provider(
        create: (context) =>
            MilestoneTasksUseCase(taskRepository: context.read()),
        lazy: true,
      ),
      // 코드로 참여하는 화면(Task 10, 이 계획 밖)이 쓸 진입점. 그 화면이
      // 아직 없으므로 lazy다 — 다른 UseCase들과 같은 이유.
      Provider(
        create: (context) =>
            JoinGroupUseCase(inviteRepository: context.read()),
        lazy: true,
      ),
      // 보드 공개범위 변경 + 태스크·히스토리 일괄 수정(Task 12). 이
      // 계획에서 가장 위험한 쓰기라 조합하는 자리를 UseCase 하나로
      // 모은다 — `DeleteBoardWithTasksUseCase`와 같은 이유(Repository
      // 셋을 걸친다, 공식 가이드가 UseCase를 두라는 첫 번째 조건).
      Provider(
        create: (context) => SetBoardVisibilityUseCase(
          boardRepository: context.read(),
          taskRepository: context.read(),
          historyRepository: context.read(),
        ),
        lazy: true,
      ),
      // 그룹 삭제·계정 탈퇴의 연쇄(Task 15) — 계정 탈퇴 화면(`router.dart`의
      // `DeleteAccountViewModel` 배선)이 쓴다.
      Provider(
        create: (context) => DeleteGroupWithContentUseCase(
          boardRepository: context.read(),
          taskRepository: context.read(),
          historyRepository: context.read(),
          groupRepository: context.read(),
        ),
        lazy: true,
      ),

      // 앱 전역 UI 상태. lazy를 끄는 이유는 생성자가 저장된 테마를 읽기
      // 때문이다 — 첫 프레임에 필요하다.
      ChangeNotifierProvider(
        create: (context) => ThemeViewModel(settingsRepository: context.read()),
        lazy: false,
      ),
      // 테마와 같은 이유로 lazy를 끈다 — 첫 프레임부터 올바른 언어로 그려야
      // 깜빡임이 없다.
      ChangeNotifierProvider(
        create: (context) =>
            LocaleViewModel(settingsRepository: context.read()),
        lazy: false,
      ),
      // 테마·언어와 같은 이유로 lazy를 끈다 — 첫 프레임부터 올바른 기간을
      // 그려야 깜빡임이 없다.
      ChangeNotifierProvider(
        create: (context) =>
            PeriodScopeViewModel(settingsRepository: context.read()),
        lazy: false,
      ),
      // 보드 목록(그리고 나중에 칸반·달력)이 함께 봐야 할 "지금 보고 있는
      // 그룹" — `PeriodScopeViewModel`과 같은 자리라 앱 전역이다. lazy를
      // 끄는 이유는 그와 달리 "첫 프레임에 필요해서"가 아니라, 그룹 목록
      // 구독을 **화면이 뜨기 전에 미리 시작**해 두기 위해서다. 로그인
      // 직후 보드 목록이 뜰 때쯤에는 이미 스냅샷이 와 있을 가능성이 높아
      // My로 보이는 로딩 창(Task 8 필수 검증 2)이 그만큼 짧아진다. lazy로
      // 두면 보드 목록 라우트가 처음 이 ViewModel을 읽는 순간에야 구독이
      // 시작돼, 매번 그 창을 처음부터 겪는다.
      ChangeNotifierProvider(
        create: (context) => GroupViewModel(
          groupRepository: context.read(),
          settingsRepository: context.read(),
          authRepository: context.read(),
        ),
        lazy: false,
      ),
    ];
