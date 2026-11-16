// 이 파일은 패키지 import를 한 줄도 쓰지 않는다 — Riverpod도, 위젯도, Task도
// 모른다. 유일한 import가 utils/dates.dart인데 그 파일도 import가 없는 순수
// Dart다(그 머리말 참고).
//
// 한때 여기에 _dateOnly 세 줄과 주 시작 공식이 복제돼 있었다. ui/core/ui/
// dates.dart가 DateUtils.dateOnly 한 줄 때문에 package:flutter/material.dart를
// import했고, domain이 그것을 끌어올 수 없었기 때문이다. 그 공식이 세 곳에
// 복제된 상태는 조용히 틀린 주를 그릴 수 있는 함정이었다 — 이제 세 곳이
// utils/dates.dart 한 벌을 쓴다.
import '../../../utils/dates.dart';

/// 달력에 놓일 막대 하나의 원본 구간.
///
/// [payload]는 막대가 어떤 데이터를 나타내는지를 담는다. 이 파일은 Task를
/// 전혀 모르므로 제네릭으로만 다룬다 — 호출부가 Task든 다른 무엇이든 넘길 수
/// 있다.
typedef Span<T> = ({T payload, DateTime start, DateTime end});

/// 레인(수직 줄) 배치가 끝난 뒤의 막대.
///
/// [lane]은 창(window) 안에서 서로 겹치는 막대들이 수직으로 몇 번째 줄에
/// 그려질지를 가리킨다(0부터 시작). [continuesBefore]/[continuesAfter]는
/// 원본 구간이 창 경계 밖으로 잘렸는지를 나타낸다 — 렌더러가 이 값을 보고
/// 막대 끝에 계속 이어짐 표시를 그린다.
typedef PlacedSpan<T> = ({
  T payload,
  DateTime start,
  DateTime end,
  int lane,
  bool continuesBefore,
  bool continuesAfter,
});

/// 클리핑된 구간 하나를 정렬·배치 전까지 들고 다니기 위한 중간 표현.
///
/// 레인을 정할 때는 클리핑된 시작/끝만 보고, 원본 시작/끝은 continuesBefore/
/// continuesAfter를 계산할 때만 다시 쓴다 — 그래서 둘 다 들고 있어야 한다.
typedef _Clipped<T> = ({
  Span<T> span,
  DateTime clippedStart,
  DateTime clippedEnd,
});

/// [spans]를 `[from, to]`(양 끝 포함) 창에 맞춰 배치한다.
///
/// 창을 완전히 벗어난 막대는 결과에서 빠진다. 창과 겹치는 막대는 양 끝이
/// 창 경계로 잘리고, 겹치지 않는 막대들 중 가장 작은 레인 인덱스를 받는다.
///
/// 레인 결정은 전적으로 정렬 순서에서 나온다: 클리핑된 시작 오름차순, 그다음
/// 클리핑된 끝 **내림차순**(끝이 포함 구간이라 같은 날 겹치면 다른 레인이
/// 필요하다), 그다음 [keyOf] 오름차순. `List.sort`는 Dart에서 안정 정렬이
/// 아니므로 이 명시적 전순서가 없으면 같은 입력도 호출마다 다른 순서로
/// 나올 수 있다 — 입력 순서를 동점 처리 기준으로 삼지 않는다.
List<PlacedSpan<T>> placeSpans<T>(
  List<Span<T>> spans,
  DateTime from,
  DateTime to,
  String Function(T) keyOf,
) {
  final windowStart = dateOnly(from);
  final windowEnd = dateOnly(to);

  final clipped = <_Clipped<T>>[];
  for (final span in spans) {
    final start = dateOnly(span.start);
    final end = dateOnly(span.end);
    // 창을 완전히 벗어난 막대는 버린다(둘 다 창보다 앞서거나, 둘 다 뒤).
    if (end.isBefore(windowStart) || start.isAfter(windowEnd)) continue;

    final clippedStart = start.isBefore(windowStart) ? windowStart : start;
    final clippedEnd = end.isAfter(windowEnd) ? windowEnd : end;
    clipped.add((span: span, clippedStart: clippedStart, clippedEnd: clippedEnd));
  }

  clipped.sort((a, b) {
    final byStart = a.clippedStart.compareTo(b.clippedStart);
    if (byStart != 0) return byStart;
    final byEndDescending = b.clippedEnd.compareTo(a.clippedEnd);
    if (byEndDescending != 0) return byEndDescending;
    return keyOf(a.span.payload).compareTo(keyOf(b.span.payload));
  });

  // laneEnds[i] = 레인 i에 지금까지 배치된 막대의 (클리핑된) 끝 날짜.
  // 레인이 비어 있는지는 "그 레인의 마지막 끝이 새 막대의 시작보다 엄격히
  // 앞서는가"로 판정한다 — 끝이 포함 구간이므로 같은 날에 걸치면 같은
  // 레인을 쓸 수 없다.
  final laneEnds = <DateTime>[];
  final result = <PlacedSpan<T>>[];

  for (final c in clipped) {
    var lane = -1;
    for (var i = 0; i < laneEnds.length; i++) {
      if (laneEnds[i].isBefore(c.clippedStart)) {
        lane = i;
        break;
      }
    }

    if (lane == -1) {
      lane = laneEnds.length;
      laneEnds.add(c.clippedEnd);
    } else {
      laneEnds[lane] = c.clippedEnd;
    }

    final originalStart = dateOnly(c.span.start);
    final originalEnd = dateOnly(c.span.end);

    result.add((
      payload: c.span.payload,
      start: c.clippedStart,
      end: c.clippedEnd,
      lane: lane,
      continuesBefore: originalStart.isBefore(windowStart),
      continuesAfter: originalEnd.isAfter(windowEnd),
    ));
  }

  return result;
}

/// [anchor]가 속한 달의 달력 그리드를 일요일 시작 6줄로 돌려준다.
///
/// 각 줄은 정확히 7일(`end` = `start` + 6일)이고, 줄 수는 달의 길이나 1일의
/// 요일과 무관하게 항상 6으로 고정된다 — 페이지를 넘길 때 그리드 높이가
/// 흔들리지 않게 하기 위해서다.
List<({DateTime start, DateTime end})> monthWeekRows(DateTime anchor) {
  // 그리드 시작 = 이번 달 1일이 속한 주의 일요일. 그 식은 [startOfWeek]
  // 하나가 들고 있다 — 여기서 다시 적으면 두 식이 어긋날 수 있고, 어긋나면
  // month 그리드와 week 창의 줄 경계가 맞지 않는다.
  final gridStart = startOfWeek(DateTime(anchor.year, anchor.month, 1));

  return List.generate(6, (i) {
    final rowStart = addDays(gridStart, i * 7);
    return (start: rowStart, end: addDays(rowStart, 6));
  });
}
