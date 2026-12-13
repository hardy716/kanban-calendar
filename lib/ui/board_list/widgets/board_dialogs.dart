import 'package:flutter/material.dart';

import '../../../domain/models/board/board.dart';
import '../../../domain/models/group/group_role.dart';
import '../../core/ui/error_feedback.dart';
import '../../core/ui/role_label.dart';
import '../../../utils/result.dart';
import '../../core/themes/board_color.dart';
import '../view_models/board_list_viewmodel.dart';
import '../../core/localization/generated/app_localizations.dart';

void showEditBoardDialog(
    BuildContext context, BoardListViewModel viewModel, Board board) {
  final controller = TextEditingController(text: board.name);
  // 다이얼로그 로컬 상태 — Save 전까지 아무것도 쓰지 않는다. 현재 값은
  // boardColorOf가 아니라 board.colorValue에서 직접 읽는다: 그 함수는
  // 폴백을 이미 적용한 색을 주므로 "색을 고른 적 없음"과 "폴백과 우연히 같은
  // 색을 직접 골랐음"을 구분하지 못한다.
  int? selectedColorValue = board.colorValue;
  // 그룹 보드일 때만 쓰인다 — 이 다이얼로그는 `canManageBoards`가 이미
  // (My이거나 admin) 걸렀으므로, `board.groupId != null`이면 호출부는
  // 반드시 admin이다. 개인 보드는 `minRole`이 애초에 null이다.
  GroupRole? selectedMinRole = board.minRole;

  showDialog(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);

      return StatefulBuilder(
        builder: (context, setState) {
          // 엔터 키와 버튼이 한 경로를 쓴다 — 생성 다이얼로그와 같은 이유.
          Future<void> submit() async {
            final name = controller.text.trim();
            if (name.isEmpty) return;

            final messenger = ScaffoldMessenger.of(context);
            Navigator.of(context).pop();

            // 이름과 색은 따로 명령한다 — Repository가 rename과
            // changeColor를 쪼갠 이유(Firestore update()는 넘긴 필드만
            // 건드리므로, 한 호출에 합치면 이름만 고치는 편집이 색을
            // 지워버릴 수 있다)가 여기서 깨지면 안 된다.
            if (name != board.name) {
              await viewModel.renameBoard
                  .execute(RenameBoardArgs(boardId: board.id, name: name));

              if (viewModel.renameBoard.result case Error(:final error)) {
                showAppErrorOn(messenger, error, l10n);
              }
            }

            if (selectedColorValue != board.colorValue) {
              await viewModel.changeBoardColor.execute(
                ChangeBoardColorArgs(
                  boardId: board.id,
                  colorValue: selectedColorValue,
                ),
              );

              if (viewModel.changeBoardColor.result case Error(:final error)) {
                showAppErrorOn(messenger, error, l10n);
              }
            }

            // 공개범위는 그룹 보드에만 있다. 이름·색과 따로 명령하는
            // 이유도 같다 — `SetBoardVisibilityUseCase`는 태스크·히스토리
            // 일괄 수정까지 거치는 무거운 쓰기라, 안 바뀌었으면 아예
            // 부르지 않는다.
            final newMinRole = selectedMinRole;
            if (newMinRole != null && newMinRole != board.minRole) {
              await viewModel.changeBoardVisibility.execute(
                ChangeBoardVisibilityArgs(
                  boardId: board.id,
                  minRole: newMinRole,
                ),
              );

              if (viewModel.changeBoardVisibility.result
                  case Error(:final error)) {
                // 일부 문서만 바뀌고 실패했을 수 있다 — UseCase 머리말이
                // 적어 둔 안전한 방향(보드는 옛 값 그대로)이지만, 바뀐
                // 것이 없다는 거짓 안도감을 주면 안 되므로 여기서도 그냥
                // 일반 오류로 알린다. 사용자는 다시 시도하면 된다 —
                // 이미 좁혀진 태스크·히스토리는 재시도가 멱등하게
                // 마저 좁힌다.
                showAppErrorOn(messenger, error, l10n);
              }
            }
          }

          Widget buildSwatch(Color color) {
            final value = color.toARGB32();
            final selected = selectedColorValue == value;
            return InkWell(
              customBorder: const CircleBorder(),
              onTap: () => setState(() => selectedColorValue = value),
              child: Container(
                key: ValueKey('board-color-swatch-$value'),
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: selected
                      ? Border.all(color: Colors.black, width: 3)
                      : null,
                ),
                child: selected
                    ? const Icon(Icons.check, color: Colors.white, size: 18)
                    : null,
              ),
            );
          }

          Widget buildDefaultChip() {
            final selected = selectedColorValue == null;
            return InkWell(
              customBorder: const CircleBorder(),
              onTap: () => setState(() => selectedColorValue = null),
              child: Container(
                key: const ValueKey('board-color-default'),
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? Colors.black : Colors.grey,
                    width: selected ? 3 : 1,
                  ),
                ),
                child: Icon(
                  selected ? Icons.check : Icons.not_interested,
                  size: 18,
                  color: selected ? Colors.black : Colors.grey,
                ),
              ),
            );
          }

          return AlertDialog(
            // 색 팔레트가 Wrap으로 여러 줄이 되므로 창이 낮으면 내용이
            // 넘친다(900x320에서 76px). AlertDialog는 액션을 고정해 주지만
            // content는 기본적으로 스크롤하지 않는다 — 켜 주면 제목과
            // 내용만 스크롤하고 Cancel/Save는 제자리에 남는다.
            scrollable: true,
            title: Text(l10n.editBoard),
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
                const SizedBox(height: 16),
                Text(l10n.color),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final color in kBoardPalette) buildSwatch(color),
                    buildDefaultChip(),
                  ],
                ),
                // 그룹 보드에만 보인다 — 개인 보드는 `board.minRole`이
                // 애초에 null이라 이 블록 자체가 나타나지 않는다.
                if (board.groupId != null) ...[
                  const SizedBox(height: 16),
                  DropdownButtonFormField<GroupRole>(
                    initialValue: selectedMinRole,
                    decoration:
                        InputDecoration(labelText: l10n.boardVisibility),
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
                child: Text(l10n.save),
              ),
            ],
          );
        },
      );
    },
  );
}

void showDeleteBoardDialog(
    BuildContext context, BoardListViewModel viewModel, Board board) async {
  // Command가 아니라 평범한 Future다 — 확인창이 **열리기 전에** 문구를
  // 정해야 하는 값이라 running/error를 그릴 자리가 없다.
  final countResult = await viewModel.taskCount(board.id);

  if (!context.mounted) return;

  final l10n = AppLocalizations.of(context);

  // 개수를 못 읽었다고 삭제를 막지는 않는다 — 숫자 없이 안내한다.
  // 실패를 0으로 바꾸면 "0개의 태스크도 함께 삭제됩니다"라고 거짓말하게
  // 된다(실제로 있었던 버그다).
  //
  // 개수가 0이면 `deleteBoardTaskLine`이 빈 문자열을 준다 — 지울 태스크가
  // 없다는 말을 덧붙일 이유가 없다. 그래서 빈 줄은 이어 붙이지 않는다.
  final taskLine = switch (countResult) {
    Ok(:final value) => l10n.deleteBoardTaskLine(value),
    Error() => l10n.allTasksAlsoDeleted,
  };
  final body = [l10n.deleteBoardConfirm(board.name), taskLine]
      .where((line) => line.isNotEmpty)
      .join('\n');

  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      // 보드 이름이 길면 본문도 여러 줄이 된다. 위와 같은 이유로 켠다.
      scrollable: true,
      title: Text(l10n.deleteBoard),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            Navigator.of(context).pop();

            // 태스크를 먼저 지우고 실패하면 보드를 남기는 순서는
            // DeleteBoardWithTasksUseCase가 보장한다 — 이 명령은 그
            // UseCase를 거친다. 연타해도 Command가 재진입을 막아 한 번만
            // 실행된다.
            await viewModel.deleteBoard.execute(board.id);

            if (viewModel.deleteBoard.result case Error(:final error)) {
              showAppErrorOn(messenger, error, l10n);
            }
          },
          child: Text(l10n.delete),
        ),
      ],
    ),
  );
}
