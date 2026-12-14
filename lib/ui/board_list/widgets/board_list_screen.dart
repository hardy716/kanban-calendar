import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/auth/auth_repository.dart';
import '../../../routing/routes.dart';
import '../../settings/view_models/theme_viewmodel.dart';
import '../../account/view_models/change_password_viewmodel.dart';
import '../../account/view_models/delete_account_viewmodel.dart';
import '../../account/view_models/switch_account_viewmodel.dart';
import '../../account/view_models/logout_viewmodel.dart';
import '../../account/widgets/account_menu_button.dart';
import '../../account/widgets/logout_button.dart';
import '../../settings/view_models/locale_viewmodel.dart';
import '../../settings/widgets/app_settings_menu.dart';
import '../../group/view_models/group_viewmodel.dart';
import '../../group/widgets/group_actions_menu.dart';
import '../../group/widgets/group_dropdown.dart';
import '../view_models/board_list_viewmodel.dart';
import 'board_add_button.dart';
import 'board_list_section.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 보드 목록 라우트의 화면. Scaffold 조립만 한다.
///
/// StatefulWidget인 이유는 [BoardListViewModel]의 생명주기 때문이다. 라우터가
/// 라우트를 그릴 때마다 ViewModel을 새로 만들어 넘기므로, 그것을 끊어줄
/// 자리는 이 화면뿐이다 — ViewModel이 Firestore 스트림을 구독하고 있어서
/// 흘려두면 떠난 화면의 리스너가 계속 돈다. Riverpod의 autoDispose가
/// 해주던 일을 여기서 손으로 한다. [KanbanScreen]과 같은 모양이다.
///
/// AppBar의 [LogoutButton]과 [ThemeToggleButton]은 둘 다 ViewModel을 받는다.
/// [LogoutViewModel]도 라우터가 만들어 넘기므로 [BoardListViewModel]과
/// 같은 자리에서 끊어준다 — 라우터가 refresh하면 둘 다 새로 들어온다.
class BoardListScreen extends StatefulWidget {
  const BoardListScreen({
    super.key,
    required this.viewModel,
    required this.logoutViewModel,
    required this.deleteAccountViewModel,
    required this.changePasswordViewModel,
    required this.switchAccountViewModel,
    required this.supportsAccountManagement,
  });

  final BoardListViewModel viewModel;
  final LogoutViewModel logoutViewModel;
  final DeleteAccountViewModel deleteAccountViewModel;
  final ChangePasswordViewModel changePasswordViewModel;
  final SwitchAccountViewModel switchAccountViewModel;

  /// 배선이 진짜 계정을 들고 있는가. [AccountMenuButton]에 그대로 넘긴다 —
  /// 거기 dartdoc에 왜 위젯이 저장소를 직접 읽지 않는지 적혀 있다.
  final bool supportsAccountManagement;

  @override
  State<BoardListScreen> createState() => _BoardListScreenState();
}

class _BoardListScreenState extends State<BoardListScreen> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.load.execute();
  }

  @override
  void didUpdateWidget(covariant BoardListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 라우터가 refresh하면 builder가 다시 돌아 새 ViewModel이 들어온다.
    // 옛 것을 여기서 끊지 않으면 그 구독이 그대로 남고, 새 것은 load를
    // 한 번도 실행하지 않아 목록이 영영 비어 보인다.
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.dispose();
      widget.viewModel.load.execute();
    }
    if (oldWidget.logoutViewModel != widget.logoutViewModel) {
      oldWidget.logoutViewModel.dispose();
    }
    if (oldWidget.deleteAccountViewModel != widget.deleteAccountViewModel) {
      oldWidget.deleteAccountViewModel.dispose();
    }
    if (oldWidget.changePasswordViewModel != widget.changePasswordViewModel) {
      oldWidget.changePasswordViewModel.dispose();
    }
    if (oldWidget.switchAccountViewModel != widget.switchAccountViewModel) {
      oldWidget.switchAccountViewModel.dispose();
    }
  }

  @override
  void dispose() {
    widget.viewModel.dispose();
    widget.logoutViewModel.dispose();
    widget.deleteAccountViewModel.dispose();
    widget.changePasswordViewModel.dispose();
    widget.switchAccountViewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groupViewModel = context.read<GroupViewModel>();

    return Scaffold(
      appBar: AppBar(
          // 옛 `Text(l10n.myBoards)` 타이틀의 자리 — 이제 My와 내 그룹
          // 사이를 고르는 드롭다운이다(Task 9). `GroupViewModel`은 앱
          // 전역이라 여기서 만들지 않고 읽기만 한다 — `AppSettingsMenu`가
          // `ThemeViewModel`·`LocaleViewModel`을 받는 것과 같은 자리다.
          // 고르는 일만 한다 — 그룹 만들기·코드로 참여는 아래
          // `GroupActionsMenu`로 옮겼다(그 위젯의 머리말 참고).
          title: GroupDropdown(viewModel: groupViewModel),
          actions: [
            // 그룹 목록을 불러오지 못했을 때만 나타난다. 누르면 다시
            // 구독한다 — Firestore 스냅샷 스트림은 오류로 끝나므로
            // 재구독 없이는 앱 재시작 말고 복구할 길이 없다
            // (`GroupViewModel.retry`의 dartdoc 참고).
            //
            // 스낵바로 알리지 않는 이유: 스트림 오류는 재구독할 때마다 다시
            // 날아와 같은 문구가 반복 노출되기 쉽다. 여기 버튼 하나가
            // 조용히 떠 있다가 고쳐지면 사라지는 쪽이 낫다.
            ListenableBuilder(
              listenable: groupViewModel,
              builder: (context, _) {
                if (!groupViewModel.loadFailed) return const SizedBox.shrink();
                return IconButton(
                  icon: const Icon(Icons.cloud_off_outlined),
                  tooltip: AppLocalizations.of(context).groupListLoadFailed,
                  onPressed: groupViewModel.retry,
                );
              },
            ),
            // 그룹 만들기·코드로 참여. 그룹이 하나도 없어도 보인다 —
            // 그룹을 처음 얻는 길이 바로 여기다.
            GroupActionsMenu(
              groupViewModel: groupViewModel,
              groupRepository: context.read(),
              joinGroupUseCase: context.read(),
              // 세션이 없으면 이 라우트에 닿기 전에 이미 /login으로
              // 리다이렉트됐다(router.dart) — 다른 AppBar 조립부의 ownerId와
              // 같은 자리 채움이다.
              uid: context.read<AuthRepository>().userId ?? '',
            ),
            // 그룹 멤버 관리 진입점(Task 11). **그룹을 보고 있을 때만**
            // 보인다 — My(개인)에는 역할 개념이 없어 관리할 멤버가 없다.
            // `groupViewModel`을 직접 듣는다 — 그룹을 바꾸면 이 버튼이
            // 그 자리에서 나타나거나 사라져야 하는데, `AppBar.actions`는
            // 한 번 지어지면 다시 빌드되지 않으니(이 build 메서드가 통째로
            // 다시 불리지 않는 한) 별도의 `ListenableBuilder`가 필요하다.
            ListenableBuilder(
              listenable: groupViewModel,
              builder: (context, _) {
                final groupId = groupViewModel.selectedGroupId;
                if (groupId == null) return const SizedBox.shrink();
                return IconButton(
                  icon: const Icon(Icons.group),
                  tooltip: AppLocalizations.of(context).manageMembers,
                  onPressed: () => context.goNamed(
                    Routes.groupMembersName,
                    pathParameters: {'groupId': groupId},
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.calendar_month),
              tooltip: AppLocalizations.of(context).calendar,
              onPressed: () => context.goNamed(Routes.calendarName),
            ),
            AppSettingsMenu(
              themeViewModel: context.read<ThemeViewModel>(),
              localeViewModel: context.read<LocaleViewModel>(),
            ),
            LogoutButton(viewModel: widget.logoutViewModel),
            AccountMenuButton(
              viewModel: widget.deleteAccountViewModel,
              changePasswordViewModel: widget.changePasswordViewModel,
              switchAccountViewModel: widget.switchAccountViewModel,
              supportsAccountManagement: widget.supportsAccountManagement,
            ),
            const SizedBox(width: 4),
          ],
        ),
        // 가로 방향에서 노치·Dynamic Island 아래로 내용이 들어가지 않게
        // 한다. 좌우만 켠다 — 위는 AppBar가 이미 처리하고(Scaffold가 본문을
        // AppBar 아래로 민다), 아래를 켜면 홈 인디케이터만큼 본문이 올라가
        // FAB 겹침 규칙(`board_list_fab_overlap_test`)이 함께 움직인다.
        //
        // 플랫폼으로 가르지 않는다. 웹·데스크톱·노치 없는 기기에서는
        // `MediaQuery.padding`이 0이라 이 위젯이 아무것도 하지 않는다.
        body: SafeArea(
          top: false,
          bottom: false,
          child: BoardListSection(viewModel: widget.viewModel),
        ),
        // 그룹을 보는 동안은 FAB 자체를 치운다 —
        // [BoardListViewModel.canManageBoards]의 dartdoc 참고. 새 알림은
        // `widget.viewModel`이 이미 그룹 전환에 맞춰 보내주므로(그룹이
        // 바뀌면 `_resubscribeBoards`가 `notifyListeners`한다), 따로
        // `GroupViewModel`을 또 듣지 않는다.
        floatingActionButton: ListenableBuilder(
          listenable: widget.viewModel,
          builder: (context, _) => widget.viewModel.canManageBoards
              ? BoardAddButton(viewModel: widget.viewModel)
              : const SizedBox.shrink(),
        ),
      );
  }
}
