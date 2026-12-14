import 'package:flutter/material.dart';

import '../../../domain/models/group/board_scope.dart';
import '../../core/localization/generated/app_localizations.dart';
import '../view_models/group_viewmodel.dart';

/// 보드 목록 AppBar의 그룹 선택 — 옛 `Text(l10n.myBoards)` 타이틀의 자리를
/// 그대로 대신한다.
///
/// **고르는 일만 한다.** My와 내 그룹들 사이를 오가는 것이 전부다. "그룹
/// 만들기"·"코드로 참여"는 [GroupActionsMenu](`group_actions_menu.dart`)로
/// 옮겼다 — 한 메뉴가 "무엇을 보는가"(선택)와 "무엇을 하는가"(실행)를 함께
/// 담고 있으면 고르려고 연 목록에 실행 항목이 섞여 보인다. 그 분리 덕분에
/// 이 위젯의 의존이 [GroupViewModel] 하나로 줄었다 — 예전에는 두 다이얼로그를
/// 열기 위해서만 `groupRepository`·`joinGroupUseCase`·`uid` 셋을 받아
/// 들고 있었다.
///
/// **상태를 갖지 않는다**(Task 9 계약). 지금 무엇이 선택돼 있는지도,
/// 어떤 그룹들이 있는지도 [GroupViewModel] 하나가 안다 — 이 위젯은 그것을
/// 듣고 그리기만 한다.
class GroupDropdown extends StatelessWidget {
  const GroupDropdown({
    super.key,
    required this.viewModel,
  });

  final GroupViewModel viewModel;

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
          onSelected: (choice) => _handle(choice),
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

  void _handle(_MenuChoice choice) {
    switch (choice) {
      case _SelectMy():
        viewModel.selectScope(const MyScope());
      case _SelectGroup(:final groupId):
        viewModel.selectScope(GroupScope(groupId));
    }
  }
}

/// 드롭다운 메뉴 선택지.
///
/// 항목이 "My"와 "그룹 하나" 둘뿐이라 `String?`(null이면 My)로도 표현할 수
/// 있지만 sealed를 유지한다 — null이 "My"를 뜻하는지 "아직 안 고름"을
/// 뜻하는지가 호출부에서 구별되지 않고, `switch`에 `default`가 없어도
/// 컴파일이 모든 경우를 다뤘음을 보장해 주는 쪽이 낫다.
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
