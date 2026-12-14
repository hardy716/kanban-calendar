import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/board/board.dart';
import '../../../routing/routes.dart';
import '../../core/themes/board_color.dart';
import '../../core/ui/breakpoints.dart';
import '../../core/ui/error_indicator.dart';
import '../view_models/board_list_viewmodel.dart';
import 'board_card.dart';
import 'board_dialogs.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 보드 목록 본문.
///
/// 로딩·오류 상태를 들고 있지 않다 — [BoardListViewModel.load]가 들고 있다.
/// 옛 `AsyncValue.when`의 세 갈래(data/loading/error)가 그대로
/// `load.running` / `load.error` / 값으로 옮겨왔다.
class BoardListSection extends StatelessWidget {
  const BoardListSection({super.key, required this.viewModel});

  final BoardListViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      // 모델과 명령을 함께 듣는다 — 목록은 모델이 알리고, 로딩·오류는
      // load가 알린다.
      listenable: Listenable.merge([viewModel, viewModel.load]),
      builder: (context, _) {
        if (viewModel.load.running) {
          return const Center(child: CircularProgressIndicator());
        }

        if (viewModel.load.error) {
          return ErrorIndicator(
            title: AppLocalizations.of(context).errorLoadingBoards,
            label: AppLocalizations.of(context).retry,
            // 옛 `ref.invalidate(boardListProvider)`의 자리다 — provider를
            // 무효화할 필요 없이 같은 명령을 한 번 더 실행하면 된다.
            onPressed: viewModel.load.execute,
          );
        }

        final boards = viewModel.boards;
        if (boards.isEmpty) {
          return _buildEmptyState(context);
        }

        return _buildBoardGrid(context, boards);
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.dashboard_outlined,
              size: 64,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context).noBoardsYet,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.5),
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).createFirstBoard,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.4),
                  ),
            ),
          ],
        ),
      );

  Widget _buildBoardGrid(BuildContext context, List<Board> boards) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth < kMobileBreakpoint
            ? 1
            : constraints.maxWidth < 900
                ? 2
                : 3;

        return GridView.builder(
          // 하단만 88(16 + FAB 56 + 16)로 늘려, 맨 끝까지 스크롤했을 때 마지막
          // 카드의 Edit/Delete가 New Board FAB 영역에 들어가 탭이 FAB로
          // 새는 것을 막는다.
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: crossAxisCount == 1 ? 3.0 : 2.0,
          ),
          itemCount: boards.length,
          itemBuilder: (context, index) {
            final board = boards[index];
            return BoardCard(
              board: board,
              // 옛 `ref.watch(boardColorProvider(board.id))`의 자리다. 이미
              // 보드를 손에 들고 있으므로 id로 되찾을 필요가 없다 —
              // 순수 함수 한 번이면 끝이고, provider보다 오히려 정확하다.
              iconColor: boardColorOf(board),
              // 전체(All)에서만 소속을 단다 — 그 외에는 목록 전체가 같은
              // 소속이라 배지가 소음이다(`BoardListViewModel.showsScopeBadge`).
              // 이름을 못 찾으면(목록이 아직 안 왔거나 방금 빠진 그룹)
              // 배지를 생략한다 — 빈 줄을 그리는 것보다 낫다.
              scopeLabel: !viewModel.showsScopeBadge
                  ? null
                  : board.groupId == null
                      ? AppLocalizations.of(context).myBoards
                      : viewModel.groupNameOf(board.groupId!),
              onTap: () {
                context.goNamed(
                  Routes.kanbanName,
                  pathParameters: {'boardId': board.id},
                  // **이 보드가 어느 그룹 것인지 함께 싣는다.** 칸반은
                  // 예전에 전역 선택(`selectedGroupId`)으로 그것을 짐작
                  // 했는데, 전체(All) 스코프에서는 그 값이 null이라 그룹
                  // 보드를 열어도 개인 쿼리가 나가 태스크가 하나도 오지
                  // 않는다. 목록은 보드마다 `groupId`를 이미 들고 있으므로
                  // 짐작할 필요가 없다(`KanbanViewModel`의 생성자 주석).
                  queryParameters: {
                    if (board.groupId != null) 'groupId': board.groupId!,
                  },
                );
              },
              // 그룹을 보는 동안은 둘 다 null이다 — `BoardCard`의
              // dartdoc과 `BoardListViewModel.canManageBoards` 참고.
              onEdit: viewModel.canManageBoards
                  ? () => showEditBoardDialog(context, viewModel, board)
                  : null,
              onDelete: viewModel.canManageBoards
                  ? () => showDeleteBoardDialog(context, viewModel, board)
                  : null,
            );
          },
        );
      },
    );
  }
}
