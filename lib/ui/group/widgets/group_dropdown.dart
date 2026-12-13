import 'package:flutter/material.dart';

import '../../../data/repositories/group/group_repository.dart';
import '../../../domain/use_cases/group/join_group_use_case.dart';
import '../../core/localization/generated/app_localizations.dart';
import '../view_models/group_viewmodel.dart';
import 'create_group_dialog.dart';
import 'join_group_dialog.dart';

/// 보드 목록 AppBar의 그룹 선택 — 옛 `Text(l10n.myBoards)` 타이틀의 자리를
/// 그대로 대신한다.
///
/// **상태를 갖지 않는다**(Task 9 계약). 지금 무엇이 선택돼 있는지도,
/// 어떤 그룹들이 있는지도 [GroupViewModel] 하나가 안다 — 이 위젯은 그것을
/// 듣고 그리기만 한다.
///
/// **[groupRepository]·[joinGroupUseCase]·[uid]는 Task 10의 두 다이얼로그를
/// 열기 위해서만 쓴다.** 이 위젯 안에서 `context.read()`로 직접 집지
/// 않는다 — `board_list_screen.dart`가 `GroupViewModel`을 읽어 내려보내는
/// 것과 같은 자리(조립 지점이 읽고, 화면은 받기만 한다)를 지킨다. 덕분에
/// 그룹을 고르거나 "My"로 돌아가는 동작만 보는 테스트는 이 셋을 가짜로
/// 채워 둬도 메뉴를 열지 않는 한 쓰일 일이 없다.
class GroupDropdown extends StatelessWidget {
  const GroupDropdown({
    super.key,
    required this.viewModel,
    required this.groupRepository,
    required this.joinGroupUseCase,
    required this.uid,
  });

  final GroupViewModel viewModel;
  final GroupRepository groupRepository;
  final JoinGroupUseCase joinGroupUseCase;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final selectedId = viewModel.selectedGroupId;
        // selectedId가 null이 아니면 GroupViewModel의 계약상 반드시
        // myGroups 안에 있다(`selectedGroupId`의 dartdoc) — 그 후보가
        // 목록에 없으면 getter 자신이 이미 null로 떨어뜨린다.
        final selectedName = selectedId == null
            ? l10n.myBoards
            : viewModel.myGroups
                .firstWhere((group) => group.id == selectedId)
                .name;

        return PopupMenuButton<_MenuChoice>(
          tooltip: l10n.switchGroup,
          onSelected: (choice) => _handle(context, choice),
          itemBuilder: (context) => [
            CheckedPopupMenuItem<_MenuChoice>(
              value: const _SelectMy(),
              checked: selectedId == null,
              child: Text(l10n.myBoards),
            ),
            for (final group in viewModel.myGroups)
              CheckedPopupMenuItem<_MenuChoice>(
                value: _SelectGroup(group.id),
                checked: group.id == selectedId,
                child: Text(group.name, overflow: TextOverflow.ellipsis),
              ),
            const PopupMenuDivider(),
            // Task 10부터 **활성**이다 — 고르면 각자의 다이얼로그가 뜬다.
            // (Task 9까지는 `enabled: false`인 자리 채움이었다.)
            PopupMenuItem<_MenuChoice>(
              value: const _CreateGroup(),
              child: Text(l10n.createGroup),
            ),
            PopupMenuItem<_MenuChoice>(
              value: const _JoinGroup(),
              child: Text(l10n.joinGroupByCode),
            ),
          ],
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  selectedName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(Icons.arrow_drop_down),
            ],
          ),
        );
      },
    );
  }

  void _handle(BuildContext context, _MenuChoice choice) {
    switch (choice) {
      case _SelectMy():
        viewModel.selectGroup(null);
      case _SelectGroup(:final groupId):
        viewModel.selectGroup(groupId);
      case _CreateGroup():
        showCreateGroupDialog(
          context,
          groupRepository: groupRepository,
          groupViewModel: viewModel,
          ownerId: uid,
        );
      case _JoinGroup():
        showJoinGroupDialog(
          context,
          joinGroupUseCase: joinGroupUseCase,
          groupViewModel: viewModel,
          uid: uid,
        );
    }
  }
}

/// 드롭다운 메뉴 선택지. `PopupMenuButton<String?>`이던 자리를 sealed
/// 타입으로 바꿨다 — "그룹 id"·"My"·"그룹 만들기"·"코드로 참여" 네 가지가
/// 전부 `String?` 하나로 뭉쳐 있으면 onSelected가 매직 문자열로 넷을
/// 갈라야 한다. sealed라 `switch`에 `default`가 없어도 컴파일이 보장한다.
sealed class _MenuChoice {
  const _MenuChoice();
}

class _SelectMy extends _MenuChoice {
  const _SelectMy();
}

class _SelectGroup extends _MenuChoice {
  const _SelectGroup(this.groupId);
  final String groupId;
}

class _CreateGroup extends _MenuChoice {
  const _CreateGroup();
}

class _JoinGroup extends _MenuChoice {
  const _JoinGroup();
}
