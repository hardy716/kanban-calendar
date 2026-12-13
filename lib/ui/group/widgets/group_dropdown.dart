import 'package:flutter/material.dart';

import '../../core/localization/generated/app_localizations.dart';
import '../view_models/group_viewmodel.dart';

/// 보드 목록 AppBar의 그룹 선택 — 옛 `Text(l10n.myBoards)` 타이틀의 자리를
/// 그대로 대신한다.
///
/// **상태를 갖지 않는다**(Task 9 계약). 지금 무엇이 선택돼 있는지도,
/// 어떤 그룹들이 있는지도 [GroupViewModel] 하나가 안다 — 이 위젯은 그것을
/// 듣고 그리기만 한다.
///
/// 그룹 만들기·코드로 참여 항목은 **비활성 상태로만** 존재한다(Task 10이
/// 그 다이얼로그를 만든다). 완전히 빼지 않는 이유는 필수 검증 1 —
/// 그룹이 하나도 없을 때 `My` 하나뿐인 드롭다운이 고장처럼 보이면 안
/// 된다는 것 — 때문이다. 눌러도 반응이 없는 회색 항목이, 누를 수조차
/// 없는 빈 메뉴보다 "여기서 더 할 수 있는 일이 있다"는 사실을 더 잘
/// 전달한다.
class GroupDropdown extends StatelessWidget {
  const GroupDropdown({super.key, required this.viewModel});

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

        return PopupMenuButton<String?>(
          tooltip: l10n.switchGroup,
          onSelected: viewModel.selectGroup,
          itemBuilder: (context) => [
            CheckedPopupMenuItem<String?>(
              checked: selectedId == null,
              child: Text(l10n.myBoards),
            ),
            for (final group in viewModel.myGroups)
              CheckedPopupMenuItem<String?>(
                value: group.id,
                checked: group.id == selectedId,
                child: Text(group.name, overflow: TextOverflow.ellipsis),
              ),
            const PopupMenuDivider(),
            // 둘 다 enabled: false다 — Task 10이 실제 다이얼로그를 잇기
            // 전까지는 선택돼도 할 일이 없다. value를 주지 않는다 —
            // 비활성 항목은 어차피 선택될 수 없어 onSelected가 그 값을
            // 받을 일이 없다.
            PopupMenuItem<String?>(
              enabled: false,
              child: Text(l10n.createGroup),
            ),
            PopupMenuItem<String?>(
              enabled: false,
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
}
