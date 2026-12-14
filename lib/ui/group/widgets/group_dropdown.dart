import 'package:flutter/material.dart';

import '../../../domain/models/group/board_scope.dart';
import '../../core/localization/generated/app_localizations.dart';
import '../view_models/group_viewmodel.dart';

/// 보드 목록 AppBar의 스코프 선택 — 옛 `Text(l10n.myBoards)` 타이틀의
/// 자리를 그대로 대신한다.
///
/// **고르는 일만 한다.** 전체·My·내 그룹들 사이를 오가는 것이 전부다.
/// "그룹 만들기"·"코드로 참여"는 [GroupActionsMenu](`group_actions_menu.dart`)로
/// 옮겼다 — 한 메뉴가 "무엇을 보는가"(선택)와 "무엇을 하는가"(실행)를 함께
/// 담고 있으면 고르려고 연 목록에 실행 항목이 섞여 보인다. 그 분리 덕분에
/// 이 위젯의 의존이 [GroupViewModel] 하나로 줄었다.
///
/// **항목은 넓은 것부터 좁은 것 순이다** — 전체, My, 그 다음 그룹들.
/// 전체가 맨 위에 있어야 "모두 보기에서 하나로 좁혀 간다"는 읽는 순서가
/// 선다.
///
/// **메뉴 값이 곧 [BoardScope]다.** 예전에는 선택지를 표현하는 별도 sealed
/// 타입이 있었는데, 그 타입이 하는 일이 "스코프로 번역되는 것"뿐이라
/// 지웠다 — 중간 타입이 하나 줄면 번역하다 틀릴 자리도 하나 준다.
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
        final scope = viewModel.scope;

        return PopupMenuButton<BoardScope>(
          tooltip: l10n.switchGroup,
          onSelected: viewModel.selectScope,
          itemBuilder: (context) => [
            CheckedPopupMenuItem<BoardScope>(
              value: const AllScope(),
              checked: scope is AllScope,
              child: Text(l10n.allBoards),
            ),
            CheckedPopupMenuItem<BoardScope>(
              value: const MyScope(),
              checked: scope is MyScope,
              child: Text(l10n.myBoards),
            ),
            for (final group in viewModel.myGroups)
              CheckedPopupMenuItem<BoardScope>(
                value: GroupScope(group.id),
                checked: scope == GroupScope(group.id),
                child: Text(group.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  _title(l10n, scope),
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

  /// 지금 스코프의 이름.
  ///
  /// 그룹 이름을 찾지 못하면 [l10n.myBoards]로 떨어뜨린다 — [GroupViewModel]의
  /// 계약상 `scope`가 [GroupScope]면 그 그룹은 반드시 `myGroups`에 있지만
  /// (`GroupViewModel.scope`의 dartdoc), 그 계약이 깨지는 날 타이틀이
  /// 비거나 예외를 던지는 것보다 My로 보이는 쪽이 낫다.
  String _title(AppLocalizations l10n, BoardScope scope) {
    switch (scope) {
      case AllScope():
        return l10n.allBoards;
      case MyScope():
        return l10n.myBoards;
      case GroupScope(:final id):
        for (final group in viewModel.myGroups) {
          if (group.id == id) return group.name;
        }
        return l10n.myBoards;
    }
  }
}
