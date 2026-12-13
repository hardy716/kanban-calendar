import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../utils/dates.dart';
import 'date_range_filter.dart';

part 'period_scope.freezed.dart';

/// 칸반과 달력이 **함께 쓰는** 기간 단위.
///
/// 한때 둘이 각자 들고 있었다 — 칸반은 임의 범위를 고르는
/// `DateRangeFilter`를, 달력은 `CalendarViewMode` + 기준일을. 서로를 몰라서
/// 화면을 옮기면 기간 감각이 끊겼고, 반복 히스토리를 "보이는 범위"만큼
/// 잘라 읽으려면 그 범위의 정의가 하나여야 했다.
///
/// **임의 범위(`3월 3일~7월 11일`)는 없다.** 일/주/월/년은 뷰 단위이고 임의
/// 범위는 필터라 한 축에 섞을 수 없다 — 5개월짜리 범위를 달력이 어느 달로
/// 띄워야 하는지에 답이 없다.
enum PeriodUnit { day, week, month, year }

@freezed
sealed class PeriodScope with _$PeriodScope {
  const PeriodScope._();

  const factory PeriodScope({
    required PeriodUnit unit,
    required DateTime anchor,
  }) = _PeriodScope;

  /// 기존 [DateRangeFilter]로 환원한다.
  ///
  /// **이 한 줄이 블라스트 반경을 묶는다.** `VisibleTasksUseCase`도
  /// `DateRangeFilter.matches`(겹침 판정)도 그 테스트도 그대로 산다 —
  /// 바뀌는 것은 범위를 **누가 정하느냐**뿐이다.
  DateRangeFilter toRange() {
    final a = dateOnly(anchor);
    return switch (unit) {
      PeriodUnit.day => DateRangeFilter(from: a, to: a),
      PeriodUnit.week => () {
          final start = startOfWeek(a);
          return DateRangeFilter(from: start, to: addDays(start, 6));
        }(),
      PeriodUnit.month => DateRangeFilter(
          from: DateTime(a.year, a.month, 1),
          to: DateTime(a.year, a.month, daysInMonth(a.year, a.month)),
        ),
      PeriodUnit.year => DateRangeFilter(
          from: DateTime(a.year, 1, 1),
          to: DateTime(a.year, 12, 31),
        ),
    };
  }

  /// 앞뒤로 한 칸 움직인다. 단위는 유지한다.
  ///
  /// `CalendarViewModel._anchor`의 전진 로직을 그대로 흡수했다. 날짜 산술은
  /// 전부 `utils/dates.dart`를 거친다 — `addMonths`가 말일을 클램프하지
  /// 않으면 1월 31일에서 "다음 달"이 11월을 건너뛰고 12월로 간다.
  PeriodScope shift(int direction) {
    final a = dateOnly(anchor);
    return copyWith(
      anchor: switch (unit) {
        PeriodUnit.day => addDays(a, direction),
        PeriodUnit.week => addDays(a, direction * 7),
        PeriodUnit.month => addMonths(a, direction),
        PeriodUnit.year => addMonths(a, direction * 12),
      },
    );
  }
}
