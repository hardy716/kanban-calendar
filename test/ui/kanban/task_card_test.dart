import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/themes/theme.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/ui/kanban/widgets/task_card.dart';

import '../../helpers/localized.dart';

/// 매뉴얼 QA 체크리스트(docs/superpowers/plans/2026-10-09-task-date-filter.md
/// Task 9)의 리사이즈/오버플로 확인 단계를 자동화한다. 데스크톱 칸반 컬럼은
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
}
