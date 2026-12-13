import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/filter/period_scope.dart';

void main() {
  group('toRange — 일', () {
    test('기준일 하루만 덮는다', () {
      final scope = PeriodScope(unit: PeriodUnit.day, anchor: DateTime(2026, 12, 16));
      final range = scope.toRange();
      expect(range.from, DateTime(2026, 12, 16));
      expect(range.to, DateTime(2026, 12, 16));
    });
  });

  group('toRange — 주', () {
    test('일요일부터 토요일까지 덮는다', () {
      // 2026-12-16은 수요일. 그 주의 일요일은 12-13.
      final scope = PeriodScope(unit: PeriodUnit.week, anchor: DateTime(2026, 12, 16));
      final range = scope.toRange();
      expect(range.from, DateTime(2026, 12, 13));
      expect(range.to, DateTime(2026, 12, 19));
    });

    test('주 시작은 utils/dates의 startOfWeek와 같다', () {
      // 식을 복제하면 달력의 줄 경계와 칸반의 범위가 어긋난다.
      final scope = PeriodScope(unit: PeriodUnit.week, anchor: DateTime(2027, 1, 1));
      expect(range0(scope).weekday, DateTime.sunday);
    });
  });

  group('toRange — 월', () {
    test('1일부터 말일까지 덮는다', () {
      final scope = PeriodScope(unit: PeriodUnit.month, anchor: DateTime(2026, 12, 16));
      final range = scope.toRange();
      expect(range.from, DateTime(2026, 12, 1));
      expect(range.to, DateTime(2026, 12, 31));
    });

    test('2월은 28일까지', () {
      final scope = PeriodScope(unit: PeriodUnit.month, anchor: DateTime(2027, 2, 10));
      expect(scope.toRange().to, DateTime(2027, 2, 28));
    });

    test('윤년 2월은 29일까지', () {
      final scope = PeriodScope(unit: PeriodUnit.month, anchor: DateTime(2028, 2, 10));
      expect(scope.toRange().to, DateTime(2028, 2, 29));
    });
  });

  group('toRange — 년', () {
    test('1월 1일부터 12월 31일까지', () {
      final scope = PeriodScope(unit: PeriodUnit.year, anchor: DateTime(2026, 6, 15));
      final range = scope.toRange();
      expect(range.from, DateTime(2026, 1, 1));
      expect(range.to, DateTime(2026, 12, 31));
    });
  });

  group('shift', () {
    test('일은 하루씩 움직인다', () {
      final scope = PeriodScope(unit: PeriodUnit.day, anchor: DateTime(2026, 12, 16));
      expect(scope.shift(1).anchor, DateTime(2026, 12, 17));
      expect(scope.shift(-1).anchor, DateTime(2026, 12, 15));
    });

    test('주는 7일씩 움직인다', () {
      final scope = PeriodScope(unit: PeriodUnit.week, anchor: DateTime(2026, 12, 16));
      expect(scope.shift(1).anchor, DateTime(2026, 12, 23));
    });

    test('월은 한 달씩 움직이고 말일을 클램프한다', () {
      // DateTime(2027, 2, 31)이 3월로 넘치는 함정 — utils/dates의 addMonths가 막는다.
      final scope = PeriodScope(unit: PeriodUnit.month, anchor: DateTime(2027, 1, 31));
      expect(scope.shift(1).anchor, DateTime(2027, 2, 28));
    });

    test('년은 한 해씩 움직인다', () {
      final scope = PeriodScope(unit: PeriodUnit.year, anchor: DateTime(2026, 6, 15));
      expect(scope.shift(1).anchor, DateTime(2027, 6, 15));
    });

    test('단위는 바뀌지 않는다', () {
      final scope = PeriodScope(unit: PeriodUnit.week, anchor: DateTime(2026, 12, 16));
      expect(scope.shift(3).unit, PeriodUnit.week);
    });
  });

  test('기준일의 시각 성분은 버린다', () {
    final scope = PeriodScope(unit: PeriodUnit.day, anchor: DateTime(2026, 12, 16, 17, 30));
    expect(scope.toRange().from, DateTime(2026, 12, 16));
  });
}

DateTime range0(PeriodScope scope) => scope.toRange().from!;
