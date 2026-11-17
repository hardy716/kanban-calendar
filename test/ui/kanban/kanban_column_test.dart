import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/themes/theme.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/ui/kanban/widgets/kanban_column.dart';

import '../../helpers/localized.dart';

/// 컬럼 헤더가 좁은 폭에서 넘치지 않는지 본다.
///
/// 실제로 372px 창에서 헤더가 1.5px 넘치는 것을 실행 중 로그로 잡았다.
/// 상태 라벨이 줄어들 수 없어서였다 — 가장 긴 'In Progress'와 두 자리
/// 개수 배지를 함께 두고 아주 좁은 폭까지 밀어 본다.
void main() {
  void setSurface(WidgetTester tester, double width, {double height = 800}) {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Task task(int i) => Task(
        id: 't$i',
        title: 'Task $i',
        status: TaskStatus.inProgress,
        boardId: 'b1',
        createdAt: DateTime(2026, 10, 1),
      );

  Widget build({
    required ThemeData theme,
    required bool isMobile,
    required double columnWidth,
  }) {
    // 모바일은 앱에서 세로 스크롤 안에 들어가고(MainAxisSize.min),
    // 데스크톱은 Expanded로 높이가 묶인다(MainAxisSize.max + Expanded).
    // 래퍼를 틀리게 주면 Expanded가 무한 높이를 받아 터지므로 분기한다.
    Widget wrap(Widget child) => isMobile
        ? SingleChildScrollView(child: child)
        : SizedBox(height: 600, child: child);

    return MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      theme: theme,
      home: Scaffold(
        body: wrap(
          SizedBox(
            width: columnWidth,
            child: KanbanColumn(
              // 'In Progress'가 라벨 중 가장 길다.
              status: TaskStatus.inProgress,
              // 두 자리 개수 배지가 헤더를 가장 넓게 만든다.
              tasks: List.generate(12, task),
              isMobile: isMobile,
              onTaskTap: (_) {},
              onTaskDelete: (_) {},
              onAddTask: () {},
              onTaskDrop: (_, __) {},
              onDragStarted: () {},
              onDragEnd: () {},
            ),
          ),
        ),
      ),
    );
  }

  final themes = {
    'light': AppTheme.lightTheme,
    'dark': AppTheme.darkTheme,
  };

  // 172는 실행 중 실제로 넘쳤던 헤더 제약 폭이다. 그보다 좁은 폭은 넣지
  // 않는다 — 라벨을 0으로 줄여도 고정 요소(펼침 아이콘·점·배지·추가 버튼)와
  // 패딩만으로 128px이 필요하므로, 그 아래는 어떤 기기에도 없는 폭이고
  // 통과시키려면 헤더를 접거나 스크롤해야 한다.
  for (final columnWidth in [172.0, 240.0, 320.0]) {
    for (final entry in themes.entries) {
      testWidgets(
        '모바일 컬럼 헤더: width=$columnWidth theme=${entry.key} 오버플로 없음',
        (tester) async {
          setSurface(tester, columnWidth);
          await tester.pumpWidget(build(
            theme: entry.value,
            isMobile: true,
            columnWidth: columnWidth,
          ));
          await tester.pump();

          expect(tester.takeException(), isNull);
          expect(find.text('12'), findsOneWidget);
        },
      );
    }
  }

  testWidgets('데스크톱 컬럼(320 고정) 헤더: 오버플로 없고 라벨 전체가 보인다',
      (tester) async {
    setSurface(tester, 1440);
    await tester.pumpWidget(build(
      theme: AppTheme.lightTheme,
      isMobile: false,
      columnWidth: 320,
    ));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('In Progress'), findsOneWidget);
  });
}
