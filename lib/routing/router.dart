import 'package:flutter/material.dart' show GlobalKey, NavigatorState;
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/repositories/auth/auth_repository.dart';
import '../data/repositories/group/group_repository.dart';
import '../data/repositories/group/invite_repository.dart';
import '../domain/models/group/group.dart';
import '../ui/board_list/view_models/board_list_viewmodel.dart';
import '../ui/board_list/widgets/board_list_screen.dart';
import '../ui/calendar/view_models/calendar_viewmodel.dart';
import '../ui/calendar/widgets/calendar_screen.dart';
import '../ui/core/ui/error_screen.dart';
import '../ui/account/view_models/change_password_viewmodel.dart';
import '../ui/account/view_models/delete_account_viewmodel.dart';
import '../ui/account/view_models/switch_account_viewmodel.dart';
import '../ui/account/view_models/logout_viewmodel.dart';
import '../ui/group/view_models/group_members_viewmodel.dart';
import '../ui/group/view_models/group_viewmodel.dart';
import '../ui/group/widgets/group_members_screen.dart';
import '../ui/kanban/view_models/kanban_viewmodel.dart';
import '../ui/kanban/widgets/kanban_screen.dart';
import '../ui/login/view_models/login_viewmodel.dart';
import '../ui/login/widgets/login_screen.dart';
import 'routes.dart';

/// [groups] 안에서 [groupId]를 찾는다. 찾지 못하면 null이다.
///
/// `GroupMembersScreen`의 라우트 빌더가 쓴다 — `GroupRepository`에는 "id로
/// 그룹 1건 읽기"가 없으므로(`GroupRepository`의 머리말), 이미 구독 중인
/// `GroupViewModel.myGroups`에서 찾는다. 못 찾으면(내가 그 사이 추방됐거나,
/// 애초에 내 그룹이 아니었거나, 목록이 아직 로딩 중이었거나) 오류 화면으로
/// 떨어뜨린다 — 이 라우트는 지금은 "보고 있던 그룹을 관리한다"는 진입점
/// 하나뿐이라 깊은 링크를 아직 지원하지 않는다.
Group? _findGroup(List<Group> groups, String groupId) {
  for (final group in groups) {
    if (group.id == groupId) return group;
  }
  return null;
}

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
                groupRepository: context.read(),
                // `_sharedProviders`에 lazy:true로 등록돼 있어 이 화면이
                // 처음 읽을 때 만들어진다(Task 15).
                deleteGroupWithContentUseCase: context.read(),
              ),
              viewModel: BoardListViewModel(
                boardRepository: context.read(),
                taskRepository: context.read(),
                deleteBoardUseCase: context.read(),
                // 그룹 보드 공개범위 변경(Task 12) — lazy:true로 등록돼
                // 있어 이 화면이 처음 읽을 때 만들어진다.
                setBoardVisibilityUseCase: context.read(),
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
                    // 앱 전역 그룹 선택 — `_sharedProviders`에 lazy:false로
                    // 등록돼 있어 여기서는 읽기만 한다. viewer 읽기 전용
                    // UI(Task 13)가 이것으로 `isReadOnly`를 계산한다.
                    groupViewModel: context.read(),
                    // **이 보드가 속한 그룹.** 보드 목록이 실어 보낸다
                    // (`board_list_section.dart`). 전역 선택으로 짐작하던
                    // 예전 방식은 전체(All) 스코프에서 깨진다 — 그때는
                    // `selectedGroupId`가 null이라 그룹 보드에 개인 쿼리가
                    // 나간다. 없으면(딥링크 등) 칸반이 전역 선택으로
                    // 떨어진다.
                    groupId: state.uri.queryParameters['groupId'],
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
              // 앱 전역 스코프 — 달력도 전체(All)에서는 그룹 태스크를
              // 함께 보여준다. 1.1.0 설계의 "달력은 개인 전용"을 되돌린
              // 자리이고, 그 이유는 `CalendarViewModel` 생성자 주석에 있다.
              groupViewModel: context.read(),
            ),
          ),
        ),
        GoRoute(
          path: Routes.groupMembersPath,
          name: Routes.groupMembersName,
          builder: (context, state) {
            final groupId = state.pathParameters['groupId']!;
            // 그룹 드롭다운이 "관리" 진입점을 보여주는 것은 그 그룹이 내
            // `myGroups`에 있을 때뿐이라(`BoardListScreen`의 AppBar 조립
            // 참고), 정상 경로에서는 여기서 찾지 못할 일이 없다. 그래도
            // 못 찾으면(그 사이 추방됐거나 목록이 비었거나) 오류 화면으로
            // 떨어뜨린다 — 이 화면이 멤버가 아닌 그룹을 그리려 드는 것보다
            // 안전하다.
            final groupViewModel = context.read<GroupViewModel>();
            final group = _findGroup(groupViewModel.myGroups, groupId);
            if (group == null) return const ErrorScreen();

            return GroupMembersScreen(
              viewModel: GroupMembersViewModel(
                groupRepository: context.read<GroupRepository>(),
                inviteRepository: context.read<InviteRepository>(),
                group: group,
                // 세션이 없으면 위의 redirect가 이미 /login으로 보냈다.
                myUid: context.read<AuthRepository>().userId ?? '',
              ),
            );
          },
        ),
        GoRoute(
          path: Routes.errorPath,
          name: Routes.errorName,
          builder: (context, state) => const ErrorScreen(),
        ),
      ],
      errorBuilder: (context, state) => const ErrorScreen(),
    );
