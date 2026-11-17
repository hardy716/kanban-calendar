import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/calendar/bar_layout.dart';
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
  PlacedSpan<Task> span, {
  required double width,
  Color? color,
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
        payload: task,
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
        payload: task,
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
        payload: task,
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
        payload: task,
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
          payload: task,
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
        payload: task,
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
        payload: task,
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
}
