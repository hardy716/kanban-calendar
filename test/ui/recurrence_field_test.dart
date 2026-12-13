import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/task/recurrence.dart';
import 'package:kanban_board/ui/core/localization/generated/app_localizations.dart';
import 'package:kanban_board/ui/task/widgets/recurrence_field.dart';

Widget wrap(Widget child) => MaterialApp(
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('마감일이 없으면 반복을 고를 수 없다', (tester) async {
    await tester.pumpWidget(wrap(RecurrenceField(
      recurrence: null,
      dueDate: null,
      onChanged: (_) {},
    )));

    expect(find.text('반복하려면 마감일이 필요합니다'), findsOneWidget);
  });

  testWidgets('마감일이 없으면 탭해도 아무 일도 일어나지 않는다 — 비활성 표시가 아니라 진짜로 막는다',
      (tester) async {
    var changes = 0;
    await tester.pumpWidget(wrap(RecurrenceField(
      recurrence: null,
      dueDate: null,
      onChanged: (_) => changes++,
    )));

    // 보이는 컨트롤이 있다면 탭해 본다 — 비활성 look만 입힌 것이라면
    // IgnorePointer가 없는 한 onChanged가 몰래 불릴 수 있다.
    await tester.tap(find.byType(RecurrenceField), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(changes, 0);
  });

  testWidgets('마감일이 있으면 매주를 고를 수 있다', (tester) async {
    Recurrence? picked;
    await tester.pumpWidget(wrap(RecurrenceField(
      recurrence: null,
      dueDate: DateTime(2026, 12, 16), // 수요일
      onChanged: (r) => picked = r,
    )));

    await tester.tap(find.text('반복 안 함'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('매주').last);
    await tester.pumpAndSettle();

    expect(picked, isA<WeeklyRecurrence>());
    expect((picked! as WeeklyRecurrence).weekdays, {DateTime.wednesday},
        reason: '마감일의 요일이 기본으로 선택돼야 한다');
  });

  testWidgets('매월은 마감일의 일자를 기본값으로 쓴다', (tester) async {
    Recurrence? picked;
    await tester.pumpWidget(wrap(RecurrenceField(
      recurrence: null,
      dueDate: DateTime(2026, 12, 10),
      onChanged: (r) => picked = r,
    )));

    await tester.tap(find.text('반복 안 함'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('매월').last);
    await tester.pumpAndSettle();

    expect((picked! as MonthlyRecurrence).dayOfMonth, 10);
  });

  testWidgets('매년은 마감일의 월·일을 기본값으로 쓴다', (tester) async {
    Recurrence? picked;
    await tester.pumpWidget(wrap(RecurrenceField(
      recurrence: null,
      dueDate: DateTime(2026, 7, 16),
      onChanged: (r) => picked = r,
    )));

    await tester.tap(find.text('반복 안 함'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('매년').last);
    await tester.pumpAndSettle();

    final yearly = picked! as YearlyRecurrence;
    expect(yearly.month, 7);
    expect(yearly.day, 16);
  });

  testWidgets('매주에서 요일을 전부 끄면 변경을 전달하지 않는다', (tester) async {
    // 빈 weekdays는 반복이 성립하지 않는다. 직렬화가 null로 떨어뜨리므로
    // 조용히 반복이 사라지는 것보다 UI에서 막는 쪽이 낫다.
    var changes = 0;
    await tester.pumpWidget(wrap(RecurrenceField(
      recurrence: const Recurrence.weekly(weekdays: {DateTime.wednesday}),
      dueDate: DateTime(2026, 12, 16),
      onChanged: (_) => changes++,
    )));

    await tester.tap(find.text('수'));
    await tester.pumpAndSettle();

    expect(changes, 0);
    expect(find.text('요일을 하나 이상 고르세요'), findsOneWidget);
  });

  testWidgets('매주에서 요일이 둘 이상이면 하나를 꺼도 변경이 전달된다', (tester) async {
    Recurrence? picked;
    await tester.pumpWidget(wrap(RecurrenceField(
      recurrence: const Recurrence.weekly(
          weekdays: {DateTime.monday, DateTime.wednesday}),
      dueDate: DateTime(2026, 12, 16),
      onChanged: (r) => picked = r,
    )));

    await tester.tap(find.text('수'));
    await tester.pumpAndSettle();

    expect(picked, isA<WeeklyRecurrence>());
    expect((picked! as WeeklyRecurrence).weekdays, {DateTime.monday});
  });

  testWidgets('이미 고른 요일이 있으면 매주 전환 때 그 값을 보존한다', (tester) async {
    Recurrence? picked;
    await tester.pumpWidget(wrap(RecurrenceField(
      recurrence: const Recurrence.weekly(weekdays: {DateTime.friday}),
      dueDate: DateTime(2026, 12, 16), // 수요일 — weekly 기본값과 다르다
      onChanged: (r) => picked = r,
    )));

    // 이미 매주이므로 드롭다운에서 다시 매주를 고르는 것과 같은 조작은
    // 없다. 대신 요일 하나를 더 켜서 기존 집합이 유지되는지만 본다.
    await tester.tap(find.text('월'));
    await tester.pumpAndSettle();

    expect((picked! as WeeklyRecurrence).weekdays,
        {DateTime.friday, DateTime.monday});
  });

  // Task 13 — viewer 읽기 전용 TaskDialog가 enabled: false로 넘긴다.
  // due==null 분기와 같은 기준으로 본다: 비활성 look이 아니라 진짜로
  // 막는지(탭해도 onChanged가 안 불리는지).
  testWidgets('enabled가 false면 마감일이 있어도 탭해서 바꿀 수 없다',
      (tester) async {
    var changes = 0;
    await tester.pumpWidget(wrap(RecurrenceField(
      recurrence: null,
      dueDate: DateTime(2026, 12, 16),
      onChanged: (_) => changes++,
      enabled: false,
    )));

    await tester.tap(find.text('반복 안 함'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(changes, 0,
        reason: 'IgnorePointer가 막아야 한다 — 드롭다운이 열려 항목을 '
            '고를 수 있으면 "비활성으로 보이기만 한다"는 뜻이다');
  });

  testWidgets('enabled 기본값은 true다 — 기존 호출부는 영향이 없다',
      (tester) async {
    Recurrence? picked;
    await tester.pumpWidget(wrap(RecurrenceField(
      recurrence: null,
      dueDate: DateTime(2026, 12, 16),
      onChanged: (r) => picked = r,
    )));

    await tester.tap(find.text('반복 안 함'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('매주').last);
    await tester.pumpAndSettle();

    expect(picked, isA<WeeklyRecurrence>());
  });
}
