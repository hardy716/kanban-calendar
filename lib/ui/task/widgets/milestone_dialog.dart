import 'package:flutter/material.dart';

import '../../core/localization/generated/app_localizations.dart';
import '../../core/ui/date_accent.dart';
import '../../core/ui/date_labels.dart';
import '../../core/ui/dates.dart';

/// [MilestoneDialog]가 돌려주는 값. `MilestoneTasksUseCase.call`의 인자와
/// 그대로 맞물린다(ownerId·boardId는 호출부가 이미 알고 있어 여기 없다).
typedef MilestoneDialogResult = ({
  String title,
  DateTime anchor,
  List<int> offsets,
});

/// `D+N` 기념일 마일스톤을 만드는 입력 창.
///
/// `TaskDialog`와 달리 상태를 들고 있다 — 여기서 고른 값은 '만들기'를 누른
/// 순간에만 쓰이고 끝나는 일회성 입력이라, `TaskDialog`/`RecurrenceField`
/// 사이처럼 값의 주인을 둘로 나눌 다른 화면이 없다.
///
/// 기본 오프셋 제안(100·365)에 더해 직접 입력도 받는다 — 제안에 없는
/// 간격(예: 결혼기념일의 1000일)을 막을 이유가 없다.
class MilestoneDialog extends StatefulWidget {
  const MilestoneDialog({super.key});

  /// 사용자가 직접 입력하지 않아도 바로 쓸 수 있도록 주는 기본 제안.
  /// D+100(백일)·D+365(1주년)는 한국에서 흔히 챙기는 연애 기념일이다.
  static const List<int> suggestedOffsets = [100, 200, 365];

  @override
  State<MilestoneDialog> createState() => _MilestoneDialogState();
}

class _MilestoneDialogState extends State<MilestoneDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _customOffsetController;
  DateTime _anchor = DateUtils.dateOnly(DateTime.now());

  /// 제안 칩 중에서 고른 것들.
  final Set<int> _selectedSuggestions = {};

  /// 직접 입력해서 더한 것들. 제안과 분리해 두는 이유는 지우는 방법이
  /// 다르기 때문이다 — 제안은 다시 탭해서 끄고, 직접 입력한 것은
  /// 칩의 삭제 아이콘으로 지운다.
  final Set<int> _customOffsets = {};

  String? _emptyError;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _customOffsetController = TextEditingController();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _customOffsetController.dispose();
    super.dispose();
  }

  /// 선택된 전체 오프셋. 제안 선택 + 직접 입력의 합집합이고, 중복은
  /// `MilestoneTasksUseCase`가 한 번 더 걸러 준다(여기서도 Set이라 이미
  /// 중복이 없다).
  Set<int> get _allOffsets => {..._selectedSuggestions, ..._customOffsets};

  Future<void> _pickAnchor() async {
    final window = PickerDateWindow.aroundToday();

    final picked = await showDatePicker(
      context: context,
      initialDate: window.clamp(_anchor),
      firstDate: window.first,
      lastDate: window.last,
      builder: (context, child) => wrapWithDateAccentTheme(context, child!),
    );

    if (picked == null) return;

    setState(() {
      _anchor = DateUtils.dateOnly(picked);
    });
  }

  void _addCustomOffset() {
    final text = _customOffsetController.text.trim();
    final value = int.tryParse(text);
    if (value == null || value <= 0) return;

    setState(() {
      _customOffsets.add(value);
      _customOffsetController.clear();
      _emptyError = null;
    });
  }

  void _create() {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;

    final offsets = _allOffsets.toList()..sort();
    if (offsets.isEmpty) {
      setState(() {
        _emptyError = AppLocalizations.of(context).milestoneEmpty;
      });
      return;
    }

    Navigator.of(context).pop((
      title: title,
      anchor: _anchor,
      offsets: offsets,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();

    return AlertDialog(
      scrollable: true,
      title: Text(l10n.milestones),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: l10n.taskTitle,
                hintText: l10n.enterTaskTitle,
              ),
              autofocus: true,
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _pickAnchor,
              borderRadius: BorderRadius.circular(4),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: l10n.milestoneAnchor,
                  suffixIcon: const Padding(
                    padding: EdgeInsets.all(12),
                    child: Icon(Icons.calendar_today, size: 18),
                  ),
                ),
                child: Text(numericDateLabel(_anchor, locale)),
              ),
            ),
            const SizedBox(height: 16),
            Text(l10n.milestoneOffsets, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final offset in MilestoneDialog.suggestedOffsets)
                  FilterChip(
                    label: Text(l10n.milestoneOffsetChip(offset)),
                    selected: _selectedSuggestions.contains(offset),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        _selectedSuggestions.add(offset);
                      } else {
                        _selectedSuggestions.remove(offset);
                      }
                      _emptyError = null;
                    }),
                  ),
                for (final offset in _customOffsets)
                  InputChip(
                    label: Text(l10n.milestoneOffsetChip(offset)),
                    onDeleted: () => setState(() {
                      _customOffsets.remove(offset);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _customOffsetController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(isDense: true),
                    onSubmitted: (_) => _addCustomOffset(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _addCustomOffset,
                  child: Text(l10n.milestoneAdd),
                ),
              ],
            ),
            if (_emptyError != null) ...[
              const SizedBox(height: 8),
              Text(
                _emptyError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _create,
          child: Text(l10n.milestoneAdd),
        ),
      ],
    );
  }
}
