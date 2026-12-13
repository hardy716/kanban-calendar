import 'package:flutter/material.dart' show GlobalKey, NavigatorState;
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/repositories/auth/auth_repository.dart';
import '../ui/board_list/view_models/board_list_viewmodel.dart';
import '../ui/board_list/widgets/board_list_screen.dart';
import '../ui/calendar/view_models/calendar_viewmodel.dart';
import '../ui/calendar/widgets/calendar_screen.dart';
import '../ui/core/ui/error_screen.dart';
import '../ui/account/view_models/change_password_viewmodel.dart';
import '../ui/account/view_models/delete_account_viewmodel.dart';
import '../ui/account/view_models/switch_account_viewmodel.dart';
import '../ui/account/view_models/logout_viewmodel.dart';
import '../ui/kanban/view_models/kanban_viewmodel.dart';
import '../ui/kanban/widgets/kanban_screen.dart';
import '../ui/login/view_models/login_viewmodel.dart';
import '../ui/login/widgets/login_screen.dart';
import 'routes.dart';

/// 앱의 라우터.
///
/// compass_app의 routing/router.dart와 같은 모양이다 — provider가 아니라
/// Repository를 받는 최상위 함수다. 그 덕에 `refreshListenable`에 넘길
/// [AuthRepository]를 생성 시점에 손에 들고 있다: 인증이 바뀌면 go_router가
/// 스스로 redirect를 다시 돌린다. 옛 `MyApp`이 손으로 리스너를 달아
/// `router.refresh()`를 부르던 자리가 이 한 줄로 사라졌다 —
/// [AuthRepository]를 `ChangeNotifier`로 둔 이유가 바로 이것이다.
GoRouter router(AuthRepository authRepository) => GoRouter(
      navigatorKey: GlobalKey<NavigatorState>(debugLabel: 'root-navigator'),
      initialLocation: Routes.loginPath,
      refreshListenable: authRepository,
      redirect: (context, state) {
        // 세션의 단일 진실은 [AuthRepository]다. `isAuthenticated`는
        // "로그인했고 이메일까지 인증됐다"는 뜻이라, 옛 조건(Riverpod의
        // `signedInEmailProvider`를 `SignedIn`일 때만 채웠다)과 정확히 같은
        // 경계다. `context.read`가 아니라 인자로 받은 것을 읽는다 — 리다이렉트
        // 규칙이 위젯 트리에 의존하지 않아야 테스트가 라우터만 세워도 된다.
        final isLoggedIn = authRepository.isAuthenticated;
        final isLoginRoute = state.matchedLocation == Routes.loginPath;

        if (!isLoggedIn && !isLoginRoute) {
          return Routes.loginPath;
        }

        if (isLoggedIn && isLoginRoute) {
          return Routes.boardListPath;
        }

        return null;
      },
      routes: [
          GoRoute(
            path: Routes.loginPath,
            name: Routes.loginName,
            // 네 라우트 모두 같은 모양이다 — 의존성은 main.dart의
            // MultiProvider에서 context.read로 받고, ViewModel은 Riverpod을
            // 모른다.
            builder: (context, state) => LoginScreen(
              viewModel: LoginViewModel(authRepository: context.read()),
            ),
          ),
          GoRoute(
            path: Routes.boardListPath,
            name: Routes.boardListName,
            builder: (context, state) => BoardListScreen(
              logoutViewModel: LogoutViewModel(authRepository: context.read()),
              changePasswordViewModel:
                  ChangePasswordViewModel(authRepository: context.read()),
              switchAccountViewModel:
                  SwitchAccountViewModel(authRepository: context.read()),
              // 계정 메뉴를 낼지는 **배선**이 정한다. 위젯이 "데모인가"를
              // 묻지 않게 하려고 조립 지점에서 읽어 내려보낸다.
              supportsAccountManagement:
                  context.read<AuthRepository>().supportsAccountManagement,
              deleteAccountViewModel: DeleteAccountViewModel(
                authRepository: context.read(),
                boardRepository: context.read(),
                taskRepository: context.read(),
                historyRepository: context.read(),
              ),
              viewModel: BoardListViewModel(
                boardRepository: context.read(),
                taskRepository: context.read(),
                deleteBoardUseCase: context.read(),
                // 앱 전역 그룹 선택 — `_sharedProviders`에 lazy:false로
                // 등록돼 있어 여기서는 읽기만 한다.
                groupViewModel: context.read(),
                // 세션이 없으면 위의 redirect가 이미 /login으로 보냈다.
                ownerId: context.read<AuthRepository>().userId ?? '',
              ),
            ),
          // 칸반을 **자식**으로 둔다. `/boards/b1`로 가면 go_router가
          // 보드 목록을 아래에 깔고 칸반을 얹으므로 pop할 것이 생긴다 —
          // iOS 가장자리 스와이프와 안드로이드 시스템 뒤로 가기가 그것을
          // 전제로 한다. 형제 최상위였을 때는 `go`가 스택을 갈아끼워
          // 돌아갈 곳이 없었다(iOS QA 결함 2).
          //
          // 대가가 하나 있다. 칸반을 보는 동안 보드 목록이 아래에 살아
          // 있으므로 그 화면의 Firestore 구독도 함께 열려 있다. 스택을
          // 가지는 일의 값이고, 덕분에 뒤로 가기가 즉시 그려진다.
          //
          // 달력은 그대로 최상위다. `/calendar`를 자식으로 내리면 주소가
          // `/boards/calendar`로 바뀌는데, 배포된 링크를 깨뜨릴 일을
          // 제스처 하나와 맞바꿀 이유가 없다. 그쪽은 AppBar 화살표로 간다.
          routes: [
            GoRoute(
              path: Routes.kanbanSubPath,
              name: Routes.kanbanName,
              builder: (context, state) {
                final boardId = state.pathParameters['boardId']!;
                return KanbanScreen(
                  viewModel: KanbanViewModel(
                    taskRepository: context.read(),
                    boardRepository: context.read(),
                    visibleTasksUseCase: context.read(),
                    milestoneTasksUseCase: context.read(),
                    // 달력과 공유하는 전역 스코프 — _sharedProviders에
                    // lazy:false로 등록돼 있어 여기서는 읽기만 한다.
                    periodScopeViewModel: context.read(),
                    // 세션이 없으면 위의 redirect가 이미 /login으로 보냈다.
                    ownerId: context.read<AuthRepository>().userId ?? '',
                    boardId: boardId,
                  ),
                );
              },
            ),
          ],
        ),
        GoRoute(
          path: Routes.calendarPath,
          name: Routes.calendarName,
          builder: (context, state) => CalendarScreen(
            viewModel: CalendarViewModel(
              taskRepository: context.read(),
              boardRepository: context.read(),
              taskHistoryRepository: context.read(),
              calendarRowsUseCase: context.read(),
              recurrenceGhostsUseCase: context.read(),
              visibleTasksUseCase: context.read(),
              yearDensityUseCase: context.read(),
              // 칸반과 공유하는 전역 스코프 — _sharedProviders에 lazy:false로
              // 등록돼 있어 여기서는 읽기만 한다.
              periodScopeViewModel: context.read(),
              // 세션이 없으면 위의 redirect가 이미 /login으로 보냈다.
              ownerId: context.read<AuthRepository>().userId ?? '',
            ),
          ),
        ),
        GoRoute(
          path: Routes.errorPath,
          name: Routes.errorName,
          builder: (context, state) => const ErrorScreen(),
        ),
      ],
      errorBuilder: (context, state) => const ErrorScreen(),
    );
