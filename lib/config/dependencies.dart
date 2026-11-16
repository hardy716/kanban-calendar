import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../data/repositories/auth/auth_repository.dart';
import '../data/repositories/auth/auth_repository_firebase.dart';
import '../data/repositories/auth/auth_repository_memory.dart';
import '../data/repositories/board/board_repository.dart';
import '../data/repositories/board/board_repository_firebase.dart';
import '../data/repositories/board/board_repository_memory.dart';
import '../data/repositories/settings/settings_repository.dart';
import '../data/repositories/settings/settings_repository_local.dart';
import '../data/repositories/task/task_repository.dart';
import '../data/repositories/task/task_repository_firebase.dart';
import '../data/repositories/task/task_repository_memory.dart';
import '../data/services/firebase_auth_service.dart';
import '../data/services/firestore_service.dart';
import '../data/services/shared_preferences_service.dart';
import '../domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import '../domain/use_cases/calendar/calendar_rows_use_case.dart';
import '../domain/use_cases/task/visible_tasks_use_case.dart';
import '../ui/core/themes/theme_viewmodel.dart';
import 'demo_data.dart';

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
      Provider.value(value: sharedPreferencesService),

      // Repositories — 데이터의 단일 진실. 소비자가 읽는 것은 추상 타입이고,
      // 어느 구현을 끼울지 고르는 자리는 여기 한 곳이다.
      // ChangeNotifierProvider인 이유는 AuthRepository가 ChangeNotifier라서다
      // — 로그아웃되면 라우터가 알아야 한다.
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
      // 기기에 남는 설정. Firebase가 아니라 로컬 저장소를 쓴다 — 테마는
      // 계정이 아니라 기기에 묶인다.
      Provider<SettingsRepository>(
        create: (context) => SettingsRepositoryLocal(
          preferences: context.read(),
        ),
      ),

      // UseCases — 화면 하나에 묶이지 않는 규칙. compass_app처럼 lazy로 둔다:
      // 그 화면에 들어가지 않으면 만들 이유가 없다.
      Provider(create: (_) => const VisibleTasksUseCase(), lazy: true),
      // 달력의 줄 배치. UseCase인 이유는 계산이 지나치게 복잡해서다 —
      // 그 파일의 dartdoc 참고.
      Provider(create: (_) => const CalendarRowsUseCase(), lazy: true),
      // Repository 둘을 걸치는 유일한 동작이라 UseCase로 둔다 —
      // 보드 삭제는 태스크를 먼저 지워야 하고, 그게 실패하면 보드를
      // 남겨야 한다.
      Provider(
        create: (context) => DeleteBoardWithTasksUseCase(
          boardRepository: context.read(),
          taskRepository: context.read(),
        ),
        lazy: true,
      ),

      // 앱 전역 UI 상태 — 화면에 묶이지 않는 유일한 ViewModel이다. 앱 전체가
      // 하나를 공유하므로 라우터가 아니라 여기서 만든다. lazy를 끄는 이유는
      // 생성자가 저장된 테마를 읽기 때문이다 — 첫 프레임에 필요하다.
      ChangeNotifierProvider(
        create: (context) => ThemeViewModel(settingsRepository: context.read()),
        lazy: false,
      ),
    ];

/// Firebase 없이 메모리에만 사는 의존성 목록. **데모 빌드가 쓴다.**
///
/// `lib/main_demo.dart`가 이것을 쓰고, `lib/main.dart`는 위의
/// [providersFirebase]를 쓴다. 둘의 차이는 **이 목록 하나뿐이다** — 화면도
/// ViewModel도 라우터도 그대로다.
///
/// 그게 Repository를 추상 타입으로 둔 이유다. 소비자가 보는 것이
/// `BoardRepository`이지 `BoardRepositoryFirebase`가 아니므로, 구현을
/// 갈아끼우는 데 바꿀 곳이 여기 한 군데다. 이 함수가 존재할 수 있다는 사실이
/// 그 추상화가 장식이 아니라는 증거다.
///
/// **영속하지 않는다.** 새로고침하면 [DemoData]로 돌아간다 — 누가 데모를
/// 어지럽혀도 다음 방문자는 항상 같은 상태를 본다. 서버에 데모 계정을 두는
/// 길도 있었지만, 그러면 공개된 비밀번호와 "누구나 탈퇴시킬 수 있는 계정"이
/// 따라온다(Auth 계정 삭제는 Firestore 규칙으로 막을 수 없다).
///
/// 테마만 예외로 로컬 저장소를 그대로 쓴다. 계정이 아니라 기기에 묶이는
/// 설정이라 데모에서도 같은 자리가 맞다.
List<SingleChildWidget> providersLocal({
  required SharedPreferencesService sharedPreferencesService,
  DateTime? now,
}) {
  final seedTime = now ?? DateTime.now();

  return [
    Provider.value(value: sharedPreferencesService),

    ChangeNotifierProvider<AuthRepository>(
      create: (_) => AuthRepositoryMemory(demoUserId: DemoData.ownerId),
    ),
    Provider<TaskRepository>(
      create: (_) => TaskRepositoryMemory(
        seed: DemoData.tasks(seedTime),
        seedOwnerId: DemoData.ownerId,
      ),
    ),
    Provider<BoardRepository>(
      create: (_) => BoardRepositoryMemory(seed: DemoData.boards(seedTime)),
    ),
    Provider<SettingsRepository>(
      create: (context) => SettingsRepositoryLocal(
        preferences: context.read(),
      ),
    ),

    // UseCase와 앱 전역 UI 상태는 운영과 **같은 것**을 쓴다. 데이터가 어디서
    // 오는지 모르는 층이므로 바꿀 이유가 없다.
    Provider(create: (_) => const VisibleTasksUseCase(), lazy: true),
    Provider(create: (_) => const CalendarRowsUseCase(), lazy: true),
    Provider(
      create: (context) => DeleteBoardWithTasksUseCase(
        boardRepository: context.read(),
        taskRepository: context.read(),
      ),
      lazy: true,
    ),
    ChangeNotifierProvider(
      create: (context) => ThemeViewModel(settingsRepository: context.read()),
      lazy: false,
    ),
  ];
}
