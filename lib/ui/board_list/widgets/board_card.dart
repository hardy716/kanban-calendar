import 'package:flutter/material.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../../domain/models/board/board.dart';
import '../../core/localization/generated/app_localizations.dart';

class BoardCard extends StatelessWidget {
  final Board board;
  final Color iconColor;
  final VoidCallback onTap;

  /// null이면 수정·삭제 아이콘을 **그리지 않는다.**
  ///
  /// My에서는 늘 그려진다. 그룹에서는 **admin일 때만** 그려진다 —
  /// `BoardListViewModel.canManageBoards`가 그 문턱을 판정하고,
  /// `BoardListSection`이 false면 둘 다 null로 넘긴다. editor·viewer에게
  /// 보이는 버튼이 눌러도 규칙에 거부당하면 버그처럼 보이므로, UI가
  /// 규칙과 같은 문턱을 미리 건다(Task 12).
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  /// 이 보드의 소속 — "내 보드" 또는 그룹 이름.
  ///
  /// **전체(All) 스코프에서만 채워진다.** 그 외에는 null이고 아무것도
  /// 그리지 않는다 — 목록의 보드가 전부 같은 소속일 때 배지는 같은 말을
  /// 반복하는 소음이다(`BoardListViewModel.showsScopeBadge`).
  final String? scopeLabel;

  const BoardCard({
    super.key,
    required this.board,
    required this.iconColor,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    this.scopeLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.dashboard,
                    color: iconColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      board.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (onEdit != null)
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      onPressed: onEdit,
                      tooltip: l10n.edit,
                    ),
                  if (onDelete != null)
                    IconButton(
                      icon: Icon(Icons.delete_outlined,
                          size: 20, color: theme.colorScheme.error),
                      onPressed: onDelete,
                      tooltip: l10n.delete,
                    ),
                ],
              ),
              if (scopeLabel != null) ...[
                const SizedBox(height: 4),
                // 아이콘 없이 글자만 둔다. 카드가 이미 색 아이콘·제목·
                // 버튼 둘을 이고 있어서, 여기에 뱃지 모양(테두리·배경)을
                // 더하면 목록이 시끄러워진다 — 필요한 것은 "어디 것인가"
                // 한 줄이지 강조가 아니다.
                Text(
                  scopeLabel!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const Spacer(),
              Text(
                // timeago도 로케일을 받는다. 넘기지 않거나 등록되지 않은
                // 로케일이면 **조용히 영어로 폴백한다**(던지지 않는다) —
                // `timeago_locales.dart` 머리말 참고.
                l10n.createdAgo(timeago.format(
                  board.createdAt,
                  locale: Localizations.localeOf(context).languageCode,
                )),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
