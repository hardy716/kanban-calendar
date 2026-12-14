import 'package:flutter/material.dart';

import '../../../data/repositories/group/group_repository.dart';
import '../../../domain/use_cases/group/join_group_use_case.dart';
import '../../core/localization/generated/app_localizations.dart';
import '../view_models/group_viewmodel.dart';
import 'create_group_dialog.dart';
import 'join_group_dialog.dart';

/// 어떤 그룹 동작인가.
enum _GroupAction { create, join }

/// AppBar의 그룹 동작 메뉴 — "그룹 만들기"와 "코드로 참여"를 함께 담는다.
///
/// **왜 [GroupDropdown]에서 떼어냈는가.** 예전에는 이 둘이 그룹 선택
/// 드롭다운의 아래쪽 항목이었다. 한 메뉴가 "무엇을 보는가"(선택)와 "무엇을
/// 하는가"(실행)를 함께 담고 있으면, 그룹을 고르려고 연 목록에 실행 항목이
/// 섞여 보인다. 드롭다운은 목록만 남기고 실행은 이 버튼으로 모았다.
///
/// **왜 아이콘 버튼 둘이 아니라 메뉴 하나인가.** [AppSettingsMenu]가 테마와
/// 언어를 한 버튼에 합친 것과 같은 이유 — AppBar의 가로 예산이다. 보드 목록
/// AppBar는 이미 액션이 다섯(멤버·달력·설정·로그아웃·계정)이고, 타이틀
/// 자리를 통째로 [GroupDropdown]이 쓴다. 버튼을 둘 더하면 지원 최소 폭
/// 360px에서 그룹 이름이 말줄임으로 잘려 "지금 어느 그룹을 보고 있는지"가
/// 사라진다 — 그 폭 예산을 왜 그렇게 아끼는지는 `AppSettingsMenu`의 머리말이
/// 숫자로 적어 두었다.
///
/// 트레이드오프는 같다: 탭이 하나 는다. 그룹 만들기·참여는 테마 전환과 달리
/// 자주 하는 일이 아니라 그 값이 더 싸다.
///
/// **[groupRepository]·[joinGroupUseCase]·[uid]는 두 다이얼로그를 열기
/// 위해서만 쓴다.** 이 위젯 안에서 `context.read()`로 직접 집지 않는다 —
/// `board_list_screen.dart`가 조립 지점에서 읽어 내려보내는 자리를 지킨다
/// (옛 `GroupDropdown`의 머리말에 있던 설명이 이쪽으로 함께 옮겨왔다).
class GroupActionsMenu extends StatelessWidget {
  const GroupActionsMenu({
    super.key,
    required this.groupViewModel,
    required this.groupRepository,
    required this.joinGroupUseCase,
    required this.uid,
  });

  final GroupViewModel groupViewModel;
  final GroupRepository groupRepository;
  final JoinGroupUseCase joinGroupUseCase;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    // ViewModel을 듣지 않는다 — 이 메뉴의 두 항목은 그룹이 하나도 없든
    // 여럿이든 **늘 같다.** 다이얼로그에 넘길 때만 쓰므로 변화를 그릴 것이
    // 없다(그룹 목록을 그리는 `GroupDropdown`과 다른 점이다).
    return PopupMenuButton<_GroupAction>(
      icon: const Icon(Icons.group_add_outlined),
      tooltip: l10n.groupActions,
      onSelected: (action) => _handle(context, action),
      itemBuilder: (context) => [
        PopupMenuItem(
          value: _GroupAction.create,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.add),
            title: Text(l10n.createGroup),
          ),
        ),
        PopupMenuItem(
          value: _GroupAction.join,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.vpn_key_outlined),
            title: Text(l10n.joinGroupByCode),
          ),
        ),
      ],
    );
  }

  void _handle(BuildContext context, _GroupAction action) {
    switch (action) {
      case _GroupAction.create:
        showCreateGroupDialog(
          context,
          groupRepository: groupRepository,
          groupViewModel: groupViewModel,
          ownerId: uid,
        );
      case _GroupAction.join:
        showJoinGroupDialog(
          context,
          joinGroupUseCase: joinGroupUseCase,
          groupViewModel: groupViewModel,
          uid: uid,
        );
    }
  }
}
