import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/calendar/bar_layout.dart';
import 'package:kanban_board/utils/dates.dart';

void main() {
  // 2026년 날짜 하나를 짧게 만드는 헬퍼.
  DateTime d(int month, int day) => DateTime(2026, month, day);

  // payload를 그대로 키로 쓰는 문자열 Span. 이 파일은 Task를 모르므로
  // keyOf는 식별자 문자열 자체를 받는 간단한 항등 함수로 충분하다.
  Span<String> span(String id, DateTime start, DateTime end) =>
      (payload: id, start: start, end: end);
  String keyOf(String s) => s;

  group('placeSpans - 창 밖 막대', () {
    test('창을 완전히 벗어난 막대는 결과에서 빠진다', () {
      final before = span('before', d(10, 1), d(10, 2));
      final after = span('after', d(10, 20), d(10, 21));
      final result = placeSpans([before, after], d(10, 5), d(10, 10), keyOf);

      expect(result, isEmpty);
    });

    test('양쪽 다 창을 벗어나 걸치는 막대는 양 끝이 잘리고 두 continuation 플래그가 모두 true', () {
      final spans = [span('a', d(9, 1), d(11, 1))];
      final result = placeSpans(spans, d(10, 1), d(10, 10), keyOf);

      expect(result, hasLength(1));
      final r = result.single;
      expect(r.start, d(10, 1));
      expect(r.end, d(10, 10));
      expect(r.continuesBefore, isTrue);
      expect(r.continuesAfter, isTrue);
    });
  });

  group('placeSpans - 레인 배치', () {
    test('한 날에 닿는 두 막대(A는 10/5 끝, B는 10/5 시작)는 포함 구간 겹침이라 다른 레인', () {
      final spans = [
        span('a', d(10, 1), d(10, 5)),
        span('b', d(10, 5), d(10, 9)),
      ];
      final result = placeSpans(spans, d(10, 1), d(10, 9), keyOf);

      final a = result.firstWhere((e) => e.payload == 'a');
      final b = result.firstWhere((e) => e.payload == 'b');
      expect(a.lane, isNot(equals(b.lane)));
    });

    test('인접한 두 막대(A는 10/4 끝, B는 10/5 시작)는 겹치지 않아 같은 레인 0', () {
      final spans = [
        span('a', d(10, 1), d(10, 4)),
        span('b', d(10, 5), d(10, 9)),
      ];
      final result = placeSpans(spans, d(10, 1), d(10, 9), keyOf);

      for (final r in result) {
        expect(r.lane, 0);
      }
    });

    test('먼저 끝난 막대가 비운 레인을 나중 막대가 재사용한다', () {
      // A 10/1-10/9 -> lane0
      // B 10/2-10/3 -> lane1 (A가 차지한 lane0은 아직 못 씀)
      // C 10/5-10/6 -> lane1 (B가 10/3에 끝나 10/5 전에 비었으므로 재사용)
      final spans = [
        span('a', d(10, 1), d(10, 9)),
        span('b', d(10, 2), d(10, 3)),
        span('c', d(10, 5), d(10, 6)),
      ];
      final result = placeSpans(spans, d(10, 1), d(10, 9), keyOf);

      final a = result.firstWhere((e) => e.payload == 'a');
      final b = result.firstWhere((e) => e.payload == 'b');
      final c = result.firstWhere((e) => e.payload == 'c');
      expect(a.lane, 0);
      expect(b.lane, 1);
      expect(c.lane, 1);
    });

    test('시작·끝이 모두 같으면 keyOf 오름차순으로 동점 처리하고, 반복 실행해도 결과가 안정적이다', () {
      // 입력 순서는 의도적으로 keyOf 순서와 반대로 둔다 — List.sort가
      // 입력 순서를 동점 처리 기준으로 쓰지 않는다는 것을 확인하기 위해서다.
      final spans = [
        span('b', d(10, 1), d(10, 5)),
        span('a', d(10, 1), d(10, 5)),
      ];

      for (var i = 0; i < 5; i++) {
        final result = placeSpans(spans, d(10, 1), d(10, 9), keyOf);
        final a = result.firstWhere((e) => e.payload == 'a');
        final b = result.firstWhere((e) => e.payload == 'b');
        expect(a.lane, 0);
        expect(b.lane, 1);
      }
    });
  });

  group('monthWeekRows', () {
    test('2026년 10월: 9/27(일) 시작, 11/7(토) 끝, 6줄, 모든 줄이 일요일 시작 7일', () {
      final rows = monthWeekRows(d(10, 1));

      expect(rows, hasLength(6));
      expect(rows.first.start, DateTime(2026, 9, 27));
      expect(rows.last.end, DateTime(2026, 11, 7));
      for (final row in rows) {
        expect(row.start.weekday % 7, 0); // 일요일
        expect(inclusiveDayCount(row.start, row.end), 7);
      }
    });

    test('2026년 11월(1일이 바로 일요일이어도) 그리드가 11/1에서 시작하고 여전히 6줄', () {
      final rows = monthWeekRows(d(11, 1));

      expect(rows, hasLength(6));
      expect(rows.first.start, DateTime(2026, 11, 1));
    });

    test('2027년 2월(28일짜리 짧은 달)도 여전히 6줄 — 달 길이와 무관한 고정 높이', () {
      final rows = monthWeekRows(DateTime(2027, 2, 1));

      expect(rows, hasLength(6));
    });

    test('2026년 3월(미국 봄철 일광절약시각 전환 포함)도 모든 줄이 자정이고 42일이 빠짐·중복 없이 연속한다', () {
      // 2026-03-08이 미국 DST 시작일이다. 요일 체크("일요일로 시작한다",
      // "7일짜리 줄이다")는 깨진 코드(Duration 기반)에서도 통과한다 —
      // 전환으로 밀린 01:00도 여전히 일요일이기 때문이다. 그래서 여기서는
      // 시각 성분이 정확히 자정(hour == 0)인지와, 6줄을 펼친 42일이 하루도
      // 빠지거나 겹치지 않고 이어지는지를 직접 확인한다.
      final rows = monthWeekRows(DateTime(2026, 3, 1));
      expect(rows, hasLength(6));

      for (final row in rows) {
        expect(row.start.hour, 0, reason: '${row.start} 의 시각 성분이 자정이 아니다');
        expect(row.end.hour, 0, reason: '${row.end} 의 시각 성분이 자정이 아니다');
      }

      final allDays = <DateTime>[];
      for (final row in rows) {
        for (var i = 0; i <= 6; i++) {
          allDays.add(addDays(row.start, i));
        }
      }

      expect(allDays, hasLength(42));

      final distinctDays = allDays.toSet();
      expect(distinctDays, hasLength(42), reason: '중복된 날짜가 있다');

      final sorted = [...allDays]..sort();
      for (var i = 1; i < sorted.length; i++) {
        expect(
          sorted[i],
          addDays(sorted[i - 1], 1),
          reason: '${sorted[i - 1]} 다음에 ${sorted[i]} — 빠진 날이 있다',
        );
      }
    });
  });

  group('안정성: 행 경계를 넘는 막대는 두 행에서 같은 레인을 유지한다', () {
    test('긴 막대(10/1-10/14)가 row0과 row1 모두에서 lane 0을 받는다', () {
      final rows = monthWeekRows(d(10, 1));
      final row0 = rows[0]; // 9/27-10/3
      final row1 = rows[1]; // 10/4-10/10

      // row1 경계(10/4)를 넘어 가는 긴 막대 하나와, row1에만 사는 짧은
      // 막대 둘(x, y) — 세 막대를 두 행 각각에 독립적으로 배치한다.
      final longBar = span('long', d(10, 1), d(10, 14));
      final x = span('x', d(10, 4), d(10, 6));
      final y = span('y', d(10, 5), d(10, 10));
      final spans = [longBar, x, y];

      final placedRow0 = placeSpans(spans, row0.start, row0.end, keyOf);
      final placedRow1 = placeSpans(spans, row1.start, row1.end, keyOf);

      // row0에는 긴 막대만 걸친다(9/27-10/3 window). x, y는 10/4 이후
      // 시작이라 row0과 전혀 겹치지 않아 결과에 없어야 한다.
      expect(placedRow0, hasLength(1));
      final longInRow0 = placedRow0.single;
      expect(longInRow0.payload, 'long');
      expect(longInRow0.lane, 0);
      expect(longInRow0.start, d(10, 1));
      expect(longInRow0.end, d(10, 3));
      expect(longInRow0.continuesBefore, isFalse);
      expect(longInRow0.continuesAfter, isTrue);

      // row1에는 셋 다 걸친다. 긴 막대는 row1에서 클리핑된 시작이 행의
      // 시작(10/4, 그 행에서 가능한 가장 이른 시작)과 같고 클리핑된 끝이
      // 가장 길어서 정렬 1순위가 되고, 그래서 lane 0을 다시 받는다 —
      // 이건 특별 케이스가 아니라 정렬 순서 자체에서 나오는 결과다.
      final longInRow1 = placedRow1.firstWhere((e) => e.payload == 'long');
      expect(longInRow1.lane, 0);
      expect(longInRow1.start, d(10, 4));
      expect(longInRow1.end, d(10, 10));
      expect(longInRow1.continuesBefore, isTrue);
      expect(longInRow1.continuesAfter, isTrue);
    });
  });

  group(
    'placeSpans - 불변식(T9 게이트 2): 양쪽 continuation 동시 true + 클리핑 폭 1일은 동시에 못 나온다',
    () {
      // §1.3(계획서)의 실측: openEnded 또는 continuesBefore/After 중
      // *하나*의 글리프 + done 체크 조합은 320px(1일 막대 43.714px)에서
      // 오버플로가 없지만, 셰브론 *둘 다*(=continuesBefore && continuesAfter)
      // + 체크를 인공으로 만들면 2.3px 오버플로가 난다 — 여유가 그만큼뿐이다.
      // `placeSpans`가 그 인공 조합(양쪽 continuation이 동시에 true이면서
      // 클리핑 폭이 1일)을 실제로 만들 수 없다는 것이 TaskBar가 안전한
      // 진짜 이유다. 말로 남기지 않고 여기 단정으로 못박는다.
      //
      // 수학적 근거: continuesBefore가 true면 원본 시작이 windowStart보다
      // 앞서 있었다는 뜻이고, 그 경우 clippedStart는 windowStart로 밀린다
      // (lib/domain/models/calendar/bar_layout.dart:72, 116-117).
      // continuesAfter가 true면 같은 식으로 clippedEnd가 windowEnd로
      // 밀린다. 그래서 둘 다 true인 결과는 반드시 clippedStart==windowStart,
      // clippedEnd==windowEnd이고, 클리핑 폭이 1일(clippedStart==clippedEnd)
      // 이려면 windowStart==windowEnd여야 한다 — 창 자체가 1일짜리일 때만
      // 가능하다. 이 앱에서 TaskBar를 실제로 그리는 창(month/week row,
      // `calendar_rows.dart`)은 항상 7일 폭이라 이 조합이 나올 수 없다.
      // (day 모드 창은 1일이지만 그 창에서는 TaskBar가 아니라 DayAgenda
      // 타일을 그린다 — bar_layout.dart 자체는 창 폭을 모르므로 이 테스트가
      // 7일 창으로 범위를 좁힌다.)
      void expectNoForbiddenCombo(List<PlacedSpan<String>> result) {
        for (final r in result) {
          final isSingleDayClip = !r.end.isAfter(r.start);
          final bothContinuation = r.continuesBefore && r.continuesAfter;
          expect(
            bothContinuation && isSingleDayClip,
            isFalse,
            reason:
                "'${r.payload}': continuesBefore && continuesAfter이면서 "
                '클리핑 폭이 1일이면 TaskBar가 오버플로한다(실측 여유 2.3px뿐).',
          );
        }
      }

      test(
        '7일 창(month/week row과 같은 폭)에서 원본 시작을 -10~+10일, 길이를 0~20일로 '
        '광범위하게 스윕해도 금지된 조합이 나오지 않는다',
        () {
          final windowStart = d(10, 1);
          final windowEnd = d(10, 7);

          for (var startOffset = -10; startOffset <= 10; startOffset++) {
            for (var durationDays = 0; durationDays <= 20; durationDays++) {
              final start = addDays(windowStart, startOffset);
              final end = addDays(start, durationDays);
              final result = placeSpans(
                [span('s', start, end)],
                windowStart,
                windowEnd,
                keyOf,
              );
              expectNoForbiddenCombo(result);
            }
          }
        },
      );

      test(
        '공허한 통과가 아님을 증명: 양쪽 continuation이 동시에 true인 경우가 실제로 나온다',
        () {
          // 창(10/1~10/7)을 완전히 뒤덮는 막대 — 둘 다 true가 되는 바로 그
          // 조합이지만, 클리핑 폭은 1일이 아니라 창 전체(7일)다.
          final result = placeSpans(
            [span('long', d(9, 1), d(11, 1))],
            d(10, 1),
            d(10, 7),
            keyOf,
          );

          expect(result, hasLength(1));
          final r = result.single;
          expect(r.continuesBefore, isTrue);
          expect(r.continuesAfter, isTrue);
          expect(inclusiveDayCount(r.start, r.end), 7);
          expectNoForbiddenCombo(result);
        },
      );
    },
  );
}
