import 'package:flutter/material.dart';

import '../../../domain/models/group/group_role.dart';
import '../../core/ui/error_feedback.dart';
import '../../core/ui/role_label.dart';
import '../../../utils/result.dart';
import '../view_models/board_list_viewmodel.dart';
import '../../core/localization/generated/app_localizations.dart';

class BoardAddButton extends StatelessWidget {
  const BoardAddButton({super.key, required this.viewModel});

  final BoardListViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      onPressed: () => _showAddBoardDialog(context),
      icon: const Icon(Icons.add),
      label: Text(AppLocalizations.of(context).newBoard),
    );
  }

  void _showAddBoardDialog(BuildContext context) {
    final controller = TextEditingController();
    // 그룹을 보는 동안만 쓰인다(`viewModel.isGroupContext`) — My에는
    // 역할 개념이 없다. 계획서의 계약대로 기본은 viewer(전체 공개).
    GroupRole selectedMinRole = GroupRole.viewer;

    showDialog(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        // 이 화면에 FAB이 보이는 동안 isGroupContext가 true면 반드시
        // admin이다 — `canManageBoards`가 이미 그렇게 걸렀다
        // (`BoardListViewModel.canManageBoards`의 dartdoc).
        final isGroupBoard = viewModel.isGroupContext;

        return StatefulBuilder(
          builder: (context, setState) {
            // 엔터 키와 버튼이 한 경로를 쓴다. 따로 두면 갈라진다 — 실제로
            // 버튼만 실패를 알리고 엔터는 조용히 삼키고 있었다.
            Future<void> submit() async {
              final name = controller.text.trim();
              if (name.isEmpty) return;

              // 다이얼로그를 먼저 닫는다. await 뒤에 닫으면, 그 사이
              // 사용자가 뒤로가기나 바깥 탭으로 이미 닫았을 때 pop()이
              // 엉뚱한 라우트를 닫는다. 메신저는 닫기 전에 잡아 둔다 —
              // State 객체라 await를 건너 살아남으므로 mounted 검사가
              // 필요 없다.
              final messenger = ScaffoldMessenger.of(context);
              Navigator.of(context).pop();

              // 결과는 try가 아니라 command.result로 읽는다 —
              // [Command.execute]는 던지지 않는 것이 계약이다.
              await viewModel.addBoard.execute(
                AddBoardArgs(
                  name: name,
                  minRole: isGroupBoard ? selectedMinRole : null,
                ),
              );

              if (viewModel.addBoard.result case Error(:final error)) {
                showAppErrorOn(messenger, error, l10n);
              }
            }

            return AlertDialog(
              // 한 줄짜리 내용이지만 아주 낮은 창에서는 이것도 넘친다.
              // 같은 파일군의 다른 다이얼로그와 동작을 맞춘다.
              scrollable: true,
              title: Text(l10n.newBoard),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: controller,
                    decoration: InputDecoration(
                      labelText: l10n.boardName,
                      hintText: l10n.enterBoardName,
                    ),
                    autofocus: true,
                    onSubmitted: (_) => submit(),
                  ),
                  // 그룹 보드를 만들 때만 공개범위를 고르게 한다 — My는
                  // 역할 개념이 없다.
                  if (isGroupBoard) ...[
                    const SizedBox(height: 16),
                    DropdownButtonFormField<GroupRole>(
                      initialValue: selectedMinRole,
                      decoration: InputDecoration(labelText: l10n.boardVisibility),
                      items: [
                        for (final role in GroupRole.values)
                          DropdownMenuItem(
                            value: role,
                            child: Text(roleLabel(role, l10n)),
                          ),
                      ],
                      onChanged: (role) {
                        if (role == null) return;
                        setState(() => selectedMinRole = role);
                      },
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: submit,
                  child: Text(l10n.create),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
