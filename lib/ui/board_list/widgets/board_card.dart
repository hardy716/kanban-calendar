import 'package:flutter/material.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../../domain/models/board/board.dart';
import '../../core/localization/generated/app_localizations.dart';

class BoardCard extends StatelessWidget {
  final Board board;
  final Color iconColor;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const BoardCard({
    super.key,
    required this.board,
    required this.iconColor,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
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
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    onPressed: onEdit,
                    tooltip: l10n.edit,
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outlined,
                        size: 20, color: theme.colorScheme.error),
                    onPressed: onDelete,
                    tooltip: l10n.delete,
                  ),
                ],
              ),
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
