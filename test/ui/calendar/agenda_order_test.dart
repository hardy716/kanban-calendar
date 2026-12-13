import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/calendar/bar_layout.dart';
import 'package:kanban_board/domain/models/calendar/calendar_entry.dart';
import 'package:kanban_board/domain/use_cases/calendar/calendar_rows_use_case.dart';
import 'package:kanban_board/ui/calendar/widgets/day_agenda.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';

import '../../helpers/localized.dart';

Task _task({
  required String id,
  required TaskStatus status,
  required String title,
}) =>
    Task(
      id: id,
      title: title,
      status: status,
      boardId: 'b1',
      startDate: DateTime(2026, 10, 23),
      dueDate: DateTime(2026, 10, 23),
      createdAt: DateTime(2026, 1, 1),
    );

PlacedSpan<CalendarEntry> _span(Task task) => (
      payload: CalendarEntry.card(task),
      start: DateTime(2026, 10, 23),
      end: DateTime(2026, 10, 23),
      lane: 0,
      continuesBefore: false,
      continuesAfter: false,
    );

// 보드 이름을 심어 줄 필요가 없어졌다 — [DayAgenda]는 더 이상 provider를
// 읽지 않고, 이름·색·탭을 인자로 받는다(기본값은 "없음"이다). 이 테스트가
// 보는 것은 순서뿐이라 그 셋을 넘기지 않는다.
Widget _wrap(CalendarRow row) => MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      home: Scaffold(body: DayAgenda(row: row)),
    );

void main() {
  group('DayAgenda — T6 태스크 순서', () {
    testWidgets(
      'status.index 오름차순, 같은 status면 title 오름차순 (id 순서와 반대로 둔다)',
      (tester) async {
        // 의도적으로 "id 오름차순"과 "status→title 오름차순"이 정반대가 되게
        // 고른다 — id로 정렬한 현재(미수정) 동작이 어떤 쌍에서도 우연히
        // 맞아떨어지지 않도록, id 순서를 원하는 순서의 완전한 역순으로 둔다.
        //
        // id 오름차순 (현재 동작이 내는 순서): Aardvark(0) → Zebra(1) →
        // Banana(2) → Apple(3)
        // 원하는 순서(status asc, 동일 status면 title asc): Apple·Banana가
        // backlog(동일 status, title로 타이브레이크) → Zebra가 done →
        // Aardvark가 fix.
        final aardvark = _task(id: '0', status: TaskStatus.fix, title: 'Aardvark');
        final zebra = _task(id: '1', status: TaskStatus.done, title: 'Zebra');
        final banana = _task(id: '2', status: TaskStatus.backlog, title: 'Banana');
        final apple = _task(id: '3', status: TaskStatus.backlog, title: 'Apple');

        // placeSpans가 day 모드에서 실제로 내놓는 순서(= id 오름차순)를
        // 그대로 흉내 낸다 — DayAgenda는 이 리스트를 받는 입장이다.
        final row = (
          start: DateTime(2026, 10, 23),
          end: DateTime(2026, 10, 23),
          spans: <PlacedSpan<CalendarEntry>>[
            _span(aardvark),
            _span(zebra),
            _span(banana),
            _span(apple),
          ],
        );

        await tester.pumpWidget(_wrap(row));
        await tester.pumpAndSettle();

        double dyOf(String title) => tester.getTopLeft(find.text(title)).dy;

        final dyApple = dyOf('Apple');
        final dyBanana = dyOf('Banana');
        final dyZebra = dyOf('Zebra');
        final dyAardvark = dyOf('Aardvark');

        // 원하는 화면상 순서(위→아래, dy 오름차순): Apple, Banana, Zebra,
        // Aardvark.
        expect(dyApple, lessThan(dyBanana));
        expect(dyBanana, lessThan(dyZebra));
        expect(dyZebra, lessThan(dyAardvark));
      },
    );
  });
}
