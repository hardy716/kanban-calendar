import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/themes/theme.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/ui/kanban/widgets/task_card.dart';

import '../../helpers/localized.dart';

/// 매뉴얼 QA 체크리스트 Task 9의 리사이즈/오버플로 확인 단계를 자동화한다. 데스크톱 칸반 컬럼은
/// 카드를 320px 고정 폭으로, 모바일은 화면 전체 폭으로 렌더링하므로 두 경우를
/// 모두 재현한다.
void main() {
  void setSurface(WidgetTester tester, double width, {double height = 800}) {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  final themes = {'light': AppTheme.lightTheme, 'dark': AppTheme.darkTheme};

  Task baseTask({
    DateTime? startDate,
    DateTime? dueDate,
    DateTime? createdAt,
    TaskStatus status = TaskStatus.backlog,
  }) {
    return Task(
      id: 't1',
      title: 'A task title long enough to stress the single-line layout',
      description:
          'A description long enough that it could wrap across lines in the card body',
      status: status,
      boardId: 'b1',
      startDate: startDate,
      dueDate: dueDate,
      createdAt: createdAt ?? DateTime(2026, 10, 1),
    );
  }

  /// cardWidth가 null이면 화면 전체 폭(모바일 칸반 컬럼의 width: null 케이스)을
  /// 그대로 쓰고, 지정하면 데스크톱 칸반 컬럼의 320px 고정 폭을 재현한다.
  Widget buildCard(
    Task task, {
    required ThemeData theme,
    double? cardWidth,
  }) {
    final card = TaskCard(task: task);
    return MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      theme: theme,
      home: Scaffold(
        body: cardWidth == null
            ? SizedBox(width: double.infinity, child: card)
            : Align(
                alignment: Alignment.topLeft,
                child: SizedBox(width: cardWidth, child: card),
              ),
      ),
    );
  }

  group('양쪽 날짜 + 오래된 createdAt (320px 고정 폭, 데스크톱 칸반 컬럼 재현)', () {
    for (final entry in themes.entries) {
      testWidgets('theme=${entry.key}: 오버플로 없음, 배지 표시', (tester) async {
        setSurface(tester, 1440);
        final task = baseTask(
          // 월경계를 걸친 두 자리 날짜 + 가장 긴 timeago 문자열(약 한 달 전)로
          // 묶었을 때만 Row로는 담을 수 없는 폭이 나온다 — Wrap을 Row로 바꾸는
          // break-it 검증에서 실제로 레드가 떠야 이 테스트가 제 역할을 한다.
          startDate: DateTime(2026, 12, 30),
          dueDate: DateTime(2026, 12, 31),
          createdAt: DateTime.now().subtract(const Duration(days: 40)),
        );
        await tester.pumpWidget(
          buildCard(task, theme: entry.value, cardWidth: 320),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        // 양쪽 날짜가 있으면 배지가 "12/30 – 12/31" 형태로 렌더링된다.
        expect(find.textContaining('12/30'), findsOneWidget);
        expect(find.byIcon(Icons.event), findsOneWidget);
      });
    }
  });

  group('같은 태스크를 좁은 모바일 화면(320px, 카드가 화면 전체 폭)에서', () {
    for (final entry in themes.entries) {
      testWidgets('theme=${entry.key}: 오버플로 없음', (tester) async {
        setSurface(tester, 320);
        final task = baseTask(
          // 월경계를 걸친 두 자리 날짜 + 가장 긴 timeago 문자열(약 한 달 전)로
          // 묶었을 때만 Row로는 담을 수 없는 폭이 나온다 — Wrap을 Row로 바꾸는
          // break-it 검증에서 실제로 레드가 떠야 이 테스트가 제 역할을 한다.
          startDate: DateTime(2026, 12, 30),
          dueDate: DateTime(2026, 12, 31),
          createdAt: DateTime.now().subtract(const Duration(days: 40)),
        );
        await tester.pumpWidget(buildCard(task, theme: entry.value));
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.textContaining('12/30'), findsOneWidget);
      });
    }
  });

  group('날짜 없는 태스크', () {
    for (final entry in themes.entries) {
      testWidgets('theme=${entry.key}: 오버플로 없음, 배지 미표시', (tester) async {
        setSurface(tester, 320);
        final task = baseTask();
        await tester.pumpWidget(
          buildCard(task, theme: entry.value, cardWidth: 320),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.byIcon(Icons.event), findsNothing);
      });
    }
  });

  group('마감일이 지난(overdue) 태스크', () {
    for (final entry in themes.entries) {
      testWidgets('theme=${entry.key}: 오버플로 없음', (tester) async {
        setSurface(tester, 320);
        // isOverdueOn은 DateUtils.dateOnly(DateTime.now())로 호출되므로
        // 시계를 흉내내지 않고 충분히 과거인 날짜를 쓴다.
        final task = baseTask(dueDate: DateTime(2020, 1, 1));
        await tester.pumpWidget(
          buildCard(task, theme: entry.value, cardWidth: 320),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.byIcon(Icons.event), findsOneWidget);
      });
    }
  });

  // ─────────────────────────────────────────────────────────────────
  // Task 13 — readOnly: 삭제 아이콘이 없고, 드래그 제스처를 실제로
  // 시도해도 아무 콜백이 불리지 않는다. onTap은 그대로 살아 있다 —
  // viewer도 태스크를 열어 볼 수는 있어야 한다.
  // ─────────────────────────────────────────────────────────────────

  Widget buildInteractiveCard(
    Task task, {
    required bool readOnly,
    VoidCallback? onTap,
    VoidCallback? onDelete,
    VoidCallback? onDragStarted,
  }) {
    return MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 320,
            child: TaskCard(
              task: task,
              onTap: onTap,
              onDelete: onDelete,
              onDragStarted: onDragStarted,
              readOnly: readOnly,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('readOnly 카드에는 삭제(x) 아이콘이 없다', (tester) async {
    final task = baseTask();
    await tester.pumpWidget(
      buildInteractiveCard(task, readOnly: true, onDelete: () {}),
    );
    await tester.pump();

    expect(find.byIcon(Icons.close), findsNothing);
  });

  testWidgets('readOnly 카드는 끌어도 onDragStarted가 불리지 않는다 — '
      'Draggable 자체가 없다', (tester) async {
    final task = baseTask();
    var dragStarted = false;
    await tester.pumpWidget(
      buildInteractiveCard(
        task,
        readOnly: true,
        onDragStarted: () => dragStarted = true,
      ),
    );
    await tester.pump();

    final center = tester.getCenter(find.byType(TaskCard));
    final gesture = await tester.startGesture(
      center,
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveTo(center + const Offset(0, 80));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(dragStarted, isFalse,
        reason: '제스처를 실제로 끝까지 시도해도 콜백이 불리지 않아야 한다 '
            '— readOnly 카드에는 Draggable이 아예 없다');
    // Draggable·LongPressDraggable 계열 위젯이 트리에 하나도 없다는
    // 것까지 확인한다 — "콜백만 비웠다"가 아니라 "집을 수 있는 것
    // 자체가 없다"는 더 강한 증거다.
    expect(find.byWidgetPredicate((w) => w is Draggable), findsNothing);
  });

  testWidgets('readOnly여도 onTap은 그대로 불린다 — viewer도 열람은 할 수 있다',
      (tester) async {
    final task = baseTask();
    var tapped = false;
    await tester.pumpWidget(
      buildInteractiveCard(task, readOnly: true, onTap: () => tapped = true),
    );
    await tester.pump();

    await tester.tap(find.byType(TaskCard));
    await tester.pump();

    expect(tapped, isTrue);
  });

  testWidgets('readOnly가 아니면(기존 동작) 삭제 아이콘이 있고 끌 수도 있다',
      (tester) async {
    final task = baseTask();
    var dragStarted = false;
    await tester.pumpWidget(
      buildInteractiveCard(
        task,
        readOnly: false,
        onDelete: () {},
        onDragStarted: () => dragStarted = true,
      ),
    );
    await tester.pump();

    expect(find.byIcon(Icons.close), findsOneWidget);

    final center = tester.getCenter(find.byType(TaskCard));
    final gesture = await tester.startGesture(
      center,
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveTo(center + const Offset(0, 80));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(dragStarted, isTrue);
  });
}
