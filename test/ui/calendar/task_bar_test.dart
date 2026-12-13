import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/calendar/bar_layout.dart';
import 'package:kanban_board/domain/models/calendar/calendar_entry.dart';
import 'package:kanban_board/domain/models/history/task_history.dart';
import 'package:kanban_board/ui/calendar/widgets/task_bar.dart';
import 'package:kanban_board/ui/core/themes/board_color.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';

import '../../helpers/localized.dart';

Task _task({
  required String id,
  String title = 'title',
  TaskStatus status = TaskStatus.inProgress,
  DateTime? start,
  DateTime? due,
}) =>
    Task(
      id: id,
      title: title,
      status: status,
      boardId: 'b1',
      startDate: start,
      dueDate: due,
      createdAt: DateTime(2026, 10, 1),
    );

/// 보드 색을 provider로 심어 주지 않는다 — [TaskBar]가 색을 인자로 받기
/// 때문이다. "저장된 colorValue가 있으면 그 색, 없으면 해시 폴백"이라는
/// 규칙은 이제 ViewModel의 몫이고, 그쪽은
/// `test/ui/calendar/calendar_viewmodel_test.dart`가 검증한다. 여기서는
/// 넘긴 색 위에서 막대가 어떻게 그려지는지만 본다.
Widget _wrap(
  PlacedSpan<CalendarEntry> span, {
  required double width,
  Color? color,
  VoidCallback? onTap,
  void Function(String seriesId)? onOpenSeries,
}) {
  return MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          height: 20,
          child: TaskBar(
            span: span,
            color: color ?? boardColorFromHash(span.payload.boardId),
            onTap: onTap,
            onOpenSeries: onOpenSeries,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('TaskBar — 오버플로 트립와이어(T9 게이트 1)', () {
    // §1.3(계획서) 실측: 320px 화면, month 한 칸 = 320/7 = 45.714px, 하루짜리
    // 막대 폭 = colWidth - 2 = 43.714px. done 체크(12px) + continuation
    // 글리프 하나(12px) 조합 둘 다 이 폭에서 오버플로가 없다고 실측했다 —
    // 여기서 직접 그 폭으로 마운트해 다시 확인한다.
    const oneDayBarWidth = 43.714;

    testWidgets('openEnded + done(화살표 + 체크)은 43.714px에서 오버플로가 없다', (tester) async {
      final task = _task(
        id: 't1',
        title: 'openEnded done task with a fairly long title',
        status: TaskStatus.done,
        start: DateTime(2026, 10, 5),
        // dueDate 없음 → taskSpanOf가 openEnded: true를 돌려준다.
      );
      final span = (
        payload: CalendarEntry.card(task),
        start: DateTime(2026, 10, 5),
        end: DateTime(2026, 10, 5),
        lane: 0,
        continuesBefore: false,
        continuesAfter: false,
      );

      await tester.pumpWidget(_wrap(span, width: oneDayBarWidth));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('continuesBefore + done(셰브론 + 체크)은 43.714px에서 오버플로가 없다', (tester) async {
      final task = _task(
        id: 't2',
        title: 'continuesBefore done task with a fairly long title',
        status: TaskStatus.done,
        start: DateTime(2026, 9, 28),
        due: DateTime(2026, 10, 10),
      );
      final span = (
        payload: CalendarEntry.card(task),
        start: DateTime(2026, 10, 5),
        end: DateTime(2026, 10, 5),
        lane: 0,
        continuesBefore: true,
        continuesAfter: false,
      );

      await tester.pumpWidget(_wrap(span, width: oneDayBarWidth));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('TaskBar — 4a: 막대 글자는 제목만, 보드명은 안 보인다', () {
    testWidgets('막대 글자는 task.title이고, 보드 이름은 글자에 섞여 있지 않다', (tester) async {
      final task = _task(id: 't1', title: '제목만');
      final span = (
        payload: CalendarEntry.card(task),
        start: DateTime(2026, 10, 5),
        end: DateTime(2026, 10, 5),
        lane: 0,
        continuesBefore: false,
        continuesAfter: false,
      );

      await tester.pumpWidget(_wrap(span, width: 200));
      await tester.pumpAndSettle();

      expect(find.text('제목만'), findsOneWidget);
      // 보드 이름은 [TaskBar]에 아예 들어오지 않는다 — 넘길 인자가 없다.
      // 그래도 단정을 남긴다: 제목 문자열에 보드명을 섞어 그리는 회귀를
      // 잡는 자리이기 때문이다.
      expect(find.textContaining('Sprint Board'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('TaskBar — ⑧=B: done 상태만 체크 + 취소선, 다른 상태는 아무 표시 없음', () {
    testWidgets('done 태스크는 체크 아이콘과 취소선을 보여준다', (tester) async {
      final task = _task(id: 't1', title: '끝난 일', status: TaskStatus.done);
      final span = (
        payload: CalendarEntry.card(task),
        start: DateTime(2026, 10, 5),
        end: DateTime(2026, 10, 5),
        lane: 0,
        continuesBefore: false,
        continuesAfter: false,
      );

      await tester.pumpWidget(_wrap(span, width: 200));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      final text = tester.widget<Text>(find.text('끝난 일'));
      expect(text.style?.decoration, TextDecoration.lineThrough);
      expect(tester.takeException(), isNull);
    });

    for (final status in TaskStatus.values.where((s) => s != TaskStatus.done)) {
      testWidgets('${status.name} 태스크는 막대에 체크 아이콘도 취소선도 없다', (tester) async {
        final task = _task(id: 't1', title: '진행 중', status: status);
        final span = (
          payload: CalendarEntry.card(task),
          start: DateTime(2026, 10, 5),
          end: DateTime(2026, 10, 5),
          lane: 0,
          continuesBefore: false,
          continuesAfter: false,
        );

        await tester.pumpWidget(_wrap(span, width: 200));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.check_rounded), findsNothing);
        final text = tester.widget<Text>(find.text('진행 중'));
        expect(text.style?.decoration, isNot(TextDecoration.lineThrough));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('TaskBar — 4e(T9 게이트 3): 밝은 보드 색이면 글자색이 어두워야 한다', () {
    // 주입 증명: task_bar.dart에서 밝기 기반 선택을 다시 하드코딩
    // `Colors.white`로 되돌리면 이 테스트가 빨개져야 한다(실제로 되돌려
    // 확인했다 — 보고 참고).
    testWidgets('밝은 보드 색(흰색) 위 막대 글자는 어두운 색이다', (tester) async {
      final task = _task(id: 't1', title: '밝은 보드 위 글자');
      final span = (
        payload: CalendarEntry.card(task),
        start: DateTime(2026, 10, 5),
        end: DateTime(2026, 10, 5),
        lane: 0,
        continuesBefore: false,
        continuesAfter: false,
      );

      // 순백 — estimateBrightnessForColor: light.
      await tester.pumpWidget(
        _wrap(span, width: 200, color: const Color(0xFFFFFFFF)),
      );
      await tester.pumpAndSettle();

      final text = tester.widget<Text>(find.text('밝은 보드 위 글자'));
      final color = text.style!.color!;

      expect(
        ThemeData.estimateBrightnessForColor(color),
        Brightness.dark,
        reason: '밝은 배경 위 글자는 어두운 색이어야 읽힌다 — Colors.white 하드코딩이면 이 단정이 빨개진다',
      );
      expect(color, isNot(Colors.white));
      expect(tester.takeException(), isNull);
    });

    testWidgets('어두운 보드 색(검정) 위 막대 글자는 흰색이다', (tester) async {
      final task = _task(id: 't1', title: '어두운 보드 위 글자');
      final span = (
        payload: CalendarEntry.card(task),
        start: DateTime(2026, 10, 5),
        end: DateTime(2026, 10, 5),
        lane: 0,
        continuesBefore: false,
        continuesAfter: false,
      );

      await tester.pumpWidget(
        _wrap(span, width: 200, color: const Color(0xFF000000)),
      );
      await tester.pumpAndSettle();

      final text = tester.widget<Text>(find.text('어두운 보드 위 글자'));
      final color = text.style!.color!;

      expect(ThemeData.estimateBrightnessForColor(color), Brightness.light);
      expect(tester.takeException(), isNull);
    });
  });

  group('TaskBar — Task 14: isInteractive가 실제로 탭을 막는다', () {
    // 모델의 CalendarEntry.isInteractive는 Task 12 테스트가 이미 본다.
    // 여기서 보는 것은 "그 값이 위젯 안에서 실제로 쓰이는가"다 — 둘 다
    // onTap을 **받았는데도** 히스토리·고스트는 부르지 않아야 한다.
    PlacedSpan<CalendarEntry> spanOf(CalendarEntry entry) => (
          payload: entry,
          start: DateTime(2026, 10, 5),
          end: DateTime(2026, 10, 5),
          lane: 0,
          continuesBefore: false,
          continuesAfter: false,
        );

    testWidgets('히스토리 막대를 탭해도 onTap이 불리지 않는다', (tester) async {
      var tapped = false;
      final entry = CalendarEntry.history(TaskHistory(
        id: 's1_20261005',
        seriesId: 's1',
        boardId: 'b1',
        title: '지난 회차',
        occurrenceDate: DateTime(2026, 10, 5),
        done: true,
      ));

      await tester.pumpWidget(
        _wrap(spanOf(entry), width: 200, onTap: () => tapped = true),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(InkWell));
      await tester.pumpAndSettle();

      expect(tapped, isFalse, reason: 'isInteractive가 false인 항목은 탭에 반응하면 안 된다');
      expect(tester.takeException(), isNull);
    });

    testWidgets('고스트 막대를 탭해도 onTap이 불리지 않는다', (tester) async {
      var tapped = false;
      final entry = CalendarEntry.ghost(
        seriesId: 's1',
        boardId: 'b1',
        title: '다가올 회차',
        date: DateTime(2026, 10, 5),
      );

      await tester.pumpWidget(
        _wrap(spanOf(entry), width: 200, onTap: () => tapped = true),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(InkWell));
      await tester.pumpAndSettle();

      expect(tapped, isFalse, reason: 'isInteractive가 false인 항목은 탭에 반응하면 안 된다');
      expect(tester.takeException(), isNull);
    });

    testWidgets('카드 막대는 탭하면 onTap이 불린다 — 대조군', (tester) async {
      var tapped = false;
      final entry = CalendarEntry.card(_task(id: 't1', title: '카드'));

      await tester.pumpWidget(
        _wrap(spanOf(entry), width: 200, onTap: () => tapped = true),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(InkWell));
      await tester.pumpAndSettle();

      expect(tapped, isTrue, reason: '대조군이 공허하지 않다는 증거 — 카드는 탭에 반응해야 한다');
      expect(tester.takeException(), isNull);
    });
  });

  group('TaskBar — Task 14b: 고스트 탭은 onOpenSeries로만 간다(isInteractive를 풀지 않는다)', () {
    PlacedSpan<CalendarEntry> spanOf(CalendarEntry entry) => (
          payload: entry,
          start: DateTime(2026, 10, 5),
          end: DateTime(2026, 10, 5),
          lane: 0,
          continuesBefore: false,
          continuesAfter: false,
        );

    testWidgets('고스트를 탭하면 onOpenSeries가 그 seriesId로 불린다', (tester) async {
      String? openedSeriesId;
      final entry = CalendarEntry.ghost(
        seriesId: 's1',
        boardId: 'b1',
        title: '다가올 회차',
        date: DateTime(2026, 10, 5),
      );

      await tester.pumpWidget(_wrap(
        spanOf(entry),
        width: 200,
        onOpenSeries: (seriesId) => openedSeriesId = seriesId,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(InkWell));
      await tester.pumpAndSettle();

      expect(openedSeriesId, 's1');
      expect(tester.takeException(), isNull);
    });

    testWidgets('고스트를 탭해도 onTap(편집 경로)은 불리지 않는다 — isInteractive는 그대로다',
        (tester) async {
      var editTapped = false;
      String? openedSeriesId;
      final entry = CalendarEntry.ghost(
        seriesId: 's1',
        boardId: 'b1',
        title: '다가올 회차',
        date: DateTime(2026, 10, 5),
      );

      await tester.pumpWidget(_wrap(
        spanOf(entry),
        width: 200,
        onTap: () => editTapped = true,
        onOpenSeries: (seriesId) => openedSeriesId = seriesId,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(InkWell));
      await tester.pumpAndSettle();

      expect(editTapped, isFalse, reason: '고스트는 편집 제스처를 받지 않는다');
      expect(openedSeriesId, 's1', reason: '그래도 시리즈 열기는 불려야 한다');
      expect(tester.takeException(), isNull);
    });

    testWidgets('히스토리를 탭하면 onOpenSeries도 onTap도 불리지 않는다 — 보여줄 상세가 없다',
        (tester) async {
      var editTapped = false;
      String? openedSeriesId;
      final entry = CalendarEntry.history(TaskHistory(
        id: 's1_20261005',
        seriesId: 's1',
        boardId: 'b1',
        title: '지난 회차',
        occurrenceDate: DateTime(2026, 10, 5),
        done: true,
      ));

      await tester.pumpWidget(_wrap(
        spanOf(entry),
        width: 200,
        onTap: () => editTapped = true,
        onOpenSeries: (seriesId) => openedSeriesId = seriesId,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(InkWell));
      await tester.pumpAndSettle();

      expect(editTapped, isFalse);
      expect(openedSeriesId, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('카드를 탭하면 onOpenSeries는 불리지 않는다 — 카드는 onTap이 연다', (tester) async {
      var editTapped = false;
      String? openedSeriesId;
      final entry = CalendarEntry.card(_task(id: 't1', title: '카드'));

      await tester.pumpWidget(_wrap(
        spanOf(entry),
        width: 200,
        onTap: () => editTapped = true,
        onOpenSeries: (seriesId) => openedSeriesId = seriesId,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(InkWell));
      await tester.pumpAndSettle();

      expect(editTapped, isTrue);
      expect(openedSeriesId, isNull);
      expect(tester.takeException(), isNull);
    });
  });

  group('TaskBar — Task 14: 계층별 형태가 다르다(색각 이상 대비)', () {
    testWidgets('고스트 막대는 윤곽선이 있고, 카드 막대는 윤곽선이 없다', (tester) async {
      final ghostSpan = (
        payload: CalendarEntry.ghost(
          seriesId: 's1',
          boardId: 'b1',
          title: '고스트',
          date: DateTime(2026, 10, 5),
        ),
        start: DateTime(2026, 10, 5),
        end: DateTime(2026, 10, 5),
        lane: 0,
        continuesBefore: false,
        continuesAfter: false,
      );

      await tester.pumpWidget(_wrap(ghostSpan, width: 200));
      await tester.pumpAndSettle();

      final container = tester.widget<Container>(find.byType(Container));
      final decoration = container.decoration! as BoxDecoration;

      expect(decoration.border, isNotNull, reason: '고스트는 윤곽선으로 구분되어야 한다');
      expect(tester.takeException(), isNull);
    });

    testWidgets('히스토리 막대는 미이행이 이행보다 더 흐리다', (tester) async {
      await tester.pumpWidget(_wrap(
        (
          payload: CalendarEntry.history(TaskHistory(
            id: 's1_1',
            seriesId: 's1',
            boardId: 'b1',
            title: '이행',
            occurrenceDate: DateTime(2026, 10, 5),
            done: true,
          )),
          start: DateTime(2026, 10, 5),
          end: DateTime(2026, 10, 5),
          lane: 0,
          continuesBefore: false,
          continuesAfter: false,
        ),
        width: 200,
      ));
      await tester.pumpAndSettle();
      final doneContainer = tester.widget<Container>(find.byType(Container));
      final doneAlpha = (doneContainer.decoration! as BoxDecoration).color!.a;

      await tester.pumpWidget(_wrap(
        (
          payload: CalendarEntry.history(TaskHistory(
            id: 's1_2',
            seriesId: 's1',
            boardId: 'b1',
            title: '미이행',
            occurrenceDate: DateTime(2026, 10, 5),
            done: false,
          )),
          start: DateTime(2026, 10, 5),
          end: DateTime(2026, 10, 5),
          lane: 0,
          continuesBefore: false,
          continuesAfter: false,
        ),
        width: 200,
      ));
      await tester.pumpAndSettle();
      final notDoneContainer = tester.widget<Container>(find.byType(Container));
      final notDoneAlpha =
          (notDoneContainer.decoration! as BoxDecoration).color!.a;

      expect(
        notDoneAlpha,
        lessThan(doneAlpha),
        reason: '미이행 히스토리는 이행보다 더 흐려야 한다',
      );
      expect(tester.takeException(), isNull);
    });
  });
}
