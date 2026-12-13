import 'package:flutter/material.dart';

import '../../../domain/models/task/recurrence.dart';
import '../../core/localization/generated/app_localizations.dart';
import '../../core/ui/date_labels.dart';

/// 태스크 다이얼로그의 반복 설정 칸.
///
/// 상태를 갖지 않는다 — 값은 [TaskDialog]가 들고, 이 위젯은 받은 값을
/// 그리고 고른 값을 [onChanged]로 되돌려 줄 뿐이다. `DateRangeFilterBar`의
/// 주석이 그 이유를 적고 있다: 값의 주인이 둘이 되면(여기와 TaskDialog)
/// 바와 본문이 서로 다른 값을 보게 된다.
///
/// 핵심 규칙 셋:
/// 1. 마감일이 없으면 비활성화한다 — 전진 엔진이 `dueDate`만 보고 돌아서,
///    고를 수 있게 두면 "반복을 걸었는데 아무 일도 안 일어나는" 침묵하는
///    실패가 된다.
/// 2. 기본값은 마감일에서 유도한다 — 매주는 마감일의 요일, 매월은 마감일의
///    일자, 매년은 마감일의 월·일. 같은 정보를 두 번 묻지 않는다.
/// 3. 빈 요일 집합을 만들 수 없다 — `recurrenceFromMap`이 `weekdays: []`를
///    null로 읽어서, 마지막 요일을 끄면 저장 뒤 조용히 반복이 사라진다.
class RecurrenceField extends StatelessWidget {
  final Recurrence? recurrence;
  final DateTime? dueDate;
  final ValueChanged<Recurrence?> onChanged;

  /// false면 조작을 막는다 — viewer 읽기 전용 [TaskDialog](Task 13)가
  /// 쓴다. 메커니즘은 규칙 1([dueDate]가 없을 때)과 같은 `IgnorePointer`다
  /// — 이 칸만 따로 `enabled` 같은 선택 항목을 Dropdown에 심지 않고, 두
  /// 비활성 사유를 같은 방법으로 막는다.
  final bool enabled;

  const RecurrenceField({
    super.key,
    required this.recurrence,
    required this.dueDate,
    required this.onChanged,
    this.enabled = true,
  });

  static const _none = 'none';
  static const _daily = 'daily';
  static const _weekly = 'weekly';
  static const _monthly = 'monthly';
  static const _yearly = 'yearly';

  String _typeOf(Recurrence? r) => switch (r) {
        null => _none,
        DailyRecurrence() => _daily,
        WeeklyRecurrence() => _weekly,
        MonthlyRecurrence() => _monthly,
        YearlyRecurrence() => _yearly,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final due = dueDate;

    // 마감일이 없으면 아예 조작 자체를 막는다(IgnorePointer) — 규칙 1.
    // `enabled: false`만으로는 **비활성으로 보일 뿐**이라 검증 기준을
    // 충족하지 못한다. 이유는 helperText가 아니라 **값 자리**에 보여준다 —
    // TaskDialog의 날짜 칸(_DateField)과 같은 한 줄짜리 InputDecorator
    // 모양을 유지해야 날짜 행에 세 번째 칸으로 나란히 놓여도 행 높이가
    // 늘지 않는다. 낮은 창에서는 그 한 줄의 여유조차 없다(task_dialog_test
    // 의 "낮은 창 높이" 회귀가 500px에서 여유가 정확히 0임을 보여준다).
    if (due == null) {
      return IgnorePointer(
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: l10n.recurrence,
            enabled: false,
          ),
          child: Text(
            l10n.recurrenceNeedsDueDate,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }

    final type = _typeOf(recurrence);

    // [enabled]가 false면(규칙 1과 별개로, 호출부가 전체를 읽기 전용으로
    // 둔 경우) 나머지를 통째로 막는다 — due==null 분기와 같은 메커니즘을
    // 재사용한다.
    return IgnorePointer(
      ignoring: !enabled,
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          initialValue: type,
          // 없으면 선택지 텍스트가 고유 너비를 요구해 좁은 폭에서 넘친다
          // (TaskDialog의 상태·보드 드롭다운과 같은 보정).
          isExpanded: true,
          decoration: InputDecoration(labelText: l10n.recurrence),
          items: [
            DropdownMenuItem(value: _none, child: Text(l10n.recurrenceNone)),
            DropdownMenuItem(
                value: _daily, child: Text(l10n.recurrenceDaily)),
            DropdownMenuItem(
                value: _weekly, child: Text(l10n.recurrenceWeekly)),
            DropdownMenuItem(
                value: _monthly, child: Text(l10n.recurrenceMonthly)),
            DropdownMenuItem(
                value: _yearly, child: Text(l10n.recurrenceYearly)),
          ],
          onChanged: (value) {
            if (value == null) return;
            onChanged(_recurrenceFor(value, due));
          },
        ),
        if (recurrence case WeeklyRecurrence(:final weekdays)) ...[
          const SizedBox(height: 8),
          _WeekdayChips(
            weekdays: weekdays,
            onToggle: (next) {
              // 빈 집합은 전달하지 않는다 — 전달하면 그 값이 TaskDialog를
              // 거쳐 그대로 저장되고, `recurrenceFromMap`이 weekdays: []를
              // null로 읽어 다음에 열 때 반복이 사라져 있다. 규칙 3.
              if (next.isEmpty) return;
              onChanged(Recurrence.weekly(weekdays: next));
            },
          ),
          const SizedBox(height: 4),
          Text(
            l10n.recurrenceNeedsWeekday,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.6),
                ),
          ),
        ],
        if (recurrence case MonthlyRecurrence(:final dayOfMonth)) ...[
          const SizedBox(height: 8),
          Text(l10n.recurrenceMonthlyLabel(dayOfMonth)),
        ],
        if (recurrence case YearlyRecurrence(:final month, :final day)) ...[
          const SizedBox(height: 8),
          Text(l10n.recurrenceYearlyLabel(month, day)),
        ],
      ],
      ),
    );
  }

  /// 유형을 바꿀 때의 기본값. 규칙 2 — 마감일에서 유도해서 같은 정보를
  /// 두 번 묻지 않는다. 이미 그 유형이었다면(요일 하나를 더 켜는 것처럼
  /// 같은 유형 안에서의 조작) 기존 값을 그대로 쓴다.
  Recurrence? _recurrenceFor(String type, DateTime due) => switch (type) {
        _none => null,
        _daily => const Recurrence.daily(),
        _weekly => Recurrence.weekly(
            weekdays: switch (recurrence) {
              WeeklyRecurrence(:final weekdays) => weekdays,
              _ => {due.weekday},
            },
          ),
        _monthly => Recurrence.monthly(
            dayOfMonth: switch (recurrence) {
              MonthlyRecurrence(:final dayOfMonth) => dayOfMonth,
              _ => due.day,
            },
          ),
        _yearly => Recurrence.yearly(
            month: switch (recurrence) {
              YearlyRecurrence(:final month) => month,
              _ => due.month,
            },
            day: switch (recurrence) {
              YearlyRecurrence(:final day) => day,
              _ => due.day,
            },
          ),
        _ => null,
      };
}

/// 요일 토글 칩 한 줄. 선택/해제를 그대로 부모에 올려 보낸다 — 빈 집합을
/// 막는 판단은 [RecurrenceField]가 한다(규칙 3을 한 곳에 둔다).
class _WeekdayChips extends StatelessWidget {
  final Set<int> weekdays;
  final ValueChanged<Set<int>> onToggle;

  const _WeekdayChips({required this.weekdays, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var day = DateTime.monday; day <= DateTime.sunday; day++)
          FilterChip(
            label: Text(weekdayAbbrev(day, locale)),
            selected: weekdays.contains(day),
            onSelected: (selected) {
              final next = Set<int>.from(weekdays);
              if (selected) {
                next.add(day);
              } else {
                next.remove(day);
              }
              onToggle(next);
            },
          ),
      ],
    );
  }
}
