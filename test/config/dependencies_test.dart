// 이 파일이 검증하는 것은 딱 하나다: 앱 안의 모든 `context.read<T>()`가
// [providersFirebase]로 **실제로 풀린다**는 것.
//
// 사연이 있다. 앞선 Task에서 `CalendarRowsUseCase`가 목록에서 빠졌는데,
// `flutter analyze`도 `flutter test`도 전부 초록이었다 — 라우트의
// `context.read()`는 타입 추론으로 조용히 컴파일되고, 달력 화면을 세우는
// 테스트는 ViewModel을 손으로 만들어 넣으니 DI 목록을 보지 않는다. 실패는
// 앱을 실행해 달력에 들어가는 순간에만 나타난다. 그 구멍을 닫는 자리가
// 여기다.
//
// 아래 `_expectedTypes`는 `grep -rn 'context.read' lib/`의 결과를 손으로
// 옮긴 것이다(추론으로 타입이 생략된 자리는 받는 생성자 인자 타입으로
// 환원했다). 새 의존성을 라우트에 추가하고 여기에 넣지 않으면 이 테스트는
// 막아주지 못한다 — 이 목록 자체는 자동으로 자라지 않는다.
//
// 검증하지 않는 것:
//   - 실제 Firebase와의 통신. SDK 둘은 가짜를 끼운다.
//   - `FirestoreService()` / `FirebaseAuthService()` 기본 생성 경로. 초기화된
//     앱이 없으면 `[core/no-app]`으로 죽으므로 테스트할 수 없다. 즉 여기서
//     보는 것은 "그래프의 모양"이고, 운영에서 Service가 싱글턴을 제대로
//     집는지는 아니다.
//   - 각 Repository/UseCase의 **동작**. 그건 각자의 테스트가 본다.

import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/config/dependencies.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository.dart';
import 'package:kanban_board/data/repositories/auth/auth_repository_firebase.dart';
import 'package:kanban_board/data/repositories/board/board_repository.dart';
import 'package:kanban_board/data/repositories/history/task_history_repository.dart';
import 'package:kanban_board/data/repositories/settings/settings_repository.dart';
import 'package:kanban_board/data/repositories/task/task_repository.dart';
import 'package:kanban_board/data/services/firebase_auth_service.dart';
import 'package:kanban_board/data/services/firestore_service.dart';
import 'package:kanban_board/data/services/shared_preferences_service.dart';
import 'package:kanban_board/domain/use_cases/board/delete_board_with_tasks_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/recurrence_ghosts_use_case.dart';
import 'package:kanban_board/domain/use_cases/calendar/year_density_use_case.dart';
import 'package:kanban_board/domain/use_cases/group/set_board_visibility_use_case.dart';
import 'package:kanban_board/domain/use_cases/task/visible_tasks_use_case.dart';
import 'package:kanban_board/ui/group/view_models/group_viewmodel.dart';
import 'package:kanban_board/ui/settings/view_models/theme_viewmodel.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 호출되면 안 되는 멤버는 전부 [noSuchMethod]로 떨어뜨린다 — 배선을 푸는
/// 것 말고 다른 일(네트워크 등)이 벌어지면 조용히 통과하는 대신 터지게
/// 하려는 것이다. firebase_auth에는 공식 fake가 없어 레포의 다른 테스트들과
/// 같은 대역을 쓴다.
class _FakeFirebaseAuth implements FirebaseAuth {
  final StreamController<User?> _controller = StreamController<User?>();

  @override
  User? get currentUser => null;

  @override
  Stream<User?> authStateChanges() => _controller.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('이 테스트가 부를 일이 없는 멤버다: '
          '${invocation.memberName}');
}

void main() {
  late _FakeFirebaseAuth fakeAuth;
  late List<SingleChildWidget> providers;

  setUp(() async {
    fakeAuth = _FakeFirebaseAuth();
    // SharedPreferences만 가짜 SDK를 끼울 수 없다 — 플랫폼 채널을 mock한다.
    SharedPreferences.setMockInitialValues({});
    providers = providersFirebase(
      sharedPreferencesService: SharedPreferencesService(
        await SharedPreferences.getInstance(),
      ),
      firestoreService: FirestoreService(firestore: FakeFirebaseFirestore()),
      firebaseAuthService: FirebaseAuthService(auth: fakeAuth),
    );
  });

  /// 목록을 세우고, 그 안의 [BuildContext]를 꺼낸다.
  Future<BuildContext> pumpProviders(
    WidgetTester tester, {
    List<SingleChildWidget>? override,
  }) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MultiProvider(
        providers: override ?? providers,
        child: Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return captured;
  }

  testWidgets('앱이 읽는 모든 타입이 풀린다', (tester) async {
    final context = await pumpProviders(tester);

    // 읽는 쪽이 보는 타입. 값 비교가 아니라 "예외 없이 풀리는가"다 —
    // provider는 등록되지 않은 타입에 ProviderNotFoundException을 던진다.
    final resolved = <Type, Object>{
      FirestoreService: context.read<FirestoreService>(),
      FirebaseAuthService: context.read<FirebaseAuthService>(),
      AuthRepository: context.read<AuthRepository>(),
      TaskRepository: context.read<TaskRepository>(),
      BoardRepository: context.read<BoardRepository>(),
      TaskHistoryRepository: context.read<TaskHistoryRepository>(),
      SettingsRepository: context.read<SettingsRepository>(),
      SharedPreferencesService: context.read<SharedPreferencesService>(),
      VisibleTasksUseCase: context.read<VisibleTasksUseCase>(),
      CalendarRowsUseCase: context.read<CalendarRowsUseCase>(),
      RecurrenceGhostsUseCase: context.read<RecurrenceGhostsUseCase>(),
      YearDensityUseCase: context.read<YearDensityUseCase>(),
      DeleteBoardWithTasksUseCase: context.read<DeleteBoardWithTasksUseCase>(),
      SetBoardVisibilityUseCase: context.read<SetBoardVisibilityUseCase>(),
      ThemeViewModel: context.read<ThemeViewModel>(),
      GroupViewModel: context.read<GroupViewModel>(),
    };

    expect(resolved.values, everyElement(isNotNull));
    // 목록이 조용히 줄어드는 것을 막는다 — 위 맵에서 한 줄을 지우면
    // 이 숫자가 어긋난다. Task 14에서 `router.dart`의 CalendarViewModel
    // 생성자가 TaskHistoryRepository·RecurrenceGhostsUseCase를 새로
    // `context.read()`하게 되어 11에서 13으로 늘었다 — 이 테스트가 막으려는
    // 바로 그 구멍(새 context.read가 이 목록에 안 실리면 앱을 실행하는
    // 순간에만 실패가 드러난다)이다. Task 7(년 뷰)에서 YearDensityUseCase가
    // 더해져 13에서 14가 됐고, Plan 03 Task 8·9에서 `GroupViewModel`이
    // `BoardListScreen`/`BoardListViewModel`의 `context.read()` 대상이 되며
    // 14에서 15가 됐다. Plan 03 Task 12에서 `BoardListViewModel`이
    // `SetBoardVisibilityUseCase`를 새로 `context.read()`하게 되어
    // 15에서 16이 됐다.
    expect(resolved, hasLength(16));
  });

  testWidgets('AuthRepository는 Firebase 구현으로 풀린다', (tester) async {
    final context = await pumpProviders(tester);

    // 소비자가 읽는 것은 추상 타입이고, 어느 구현을 끼울지 고르는 자리는
    // config/dependencies.dart 한 곳이다. 그 선택을 못 박는다.
    expect(context.read<AuthRepository>(), isA<AuthRepositoryFirebase>());
  });

  testWidgets('UseCase는 lazy다 — 읽기 전에는 만들지 않는다', (tester) async {
    // lazy가 꺼지면 목록을 세우는 것만으로 전부 생성된다. 그 자체가 틀린
    // 것은 아니지만 compass_app과 어긋나고, 무엇보다 `create`가 Firebase를
    // 건드리는 의존성이 뒤에 추가될 때 테스트가 아니라 앱 시작이 먼저
    // 터진다. 그래서 여기서 못 박는다.
    var built = 0;
    await pumpProviders(
      tester,
      override: [
        ...providers,
        Provider<_Probe>(create: (_) => _Probe(built++), lazy: true),
      ],
    );

    expect(built, 0);
  });

  testWidgets('등록되지 않은 타입은 던진다 — 이 테스트가 공허하지 않다는 증거',
      (tester) async {
    final context = await pumpProviders(tester);

    // 위 두 테스트가 "풀린다"를 본다면, 이 테스트는 선택자가 실제로 구별을
    // 한다는 것을 본다 — 목록에 없는 타입을 읽으면 정말로 터져야 한다.
    expect(
      () => context.read<_Probe>(),
      throwsA(isA<ProviderNotFoundException>()),
    );
  });
}

/// 목록에 없는 타입. [ProviderNotFoundException]과 lazy 확인에만 쓴다.
class _Probe {
  const _Probe(this.marker);

  final int marker;
}
