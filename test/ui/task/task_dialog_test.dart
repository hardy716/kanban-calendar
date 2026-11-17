import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/themes/theme.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/ui/task/widgets/task_dialog.dart';

import '../../helpers/localized.dart';

/// 매뉴얼 QA 체크리스트(docs/superpowers/plans/2026-10-09-task-date-filter.md
/// Task 9)의 리사이즈/오버플로 확인 단계를 자동화한다. TaskDialog는
/// LayoutBuilder로 좁은 폭에서 Column, 넓은 폭에서 Row로 날짜 필드를
/// 배치하므로 양쪽 분기를 모두 넓힌다.
void main() {
  void setSurface(WidgetTester tester, double width, {double height = 800}) {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  final themes = {'light': AppTheme.lightTheme, 'dark': AppTheme.darkTheme};

  Widget buildDialog({Task? task, required ThemeData theme}) {
    return MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      theme: theme,
      home: TaskDialog(
        task: task,
        initialStatus: TaskStatus.backlog,
        boardId: 'b1',
      ),
    );
  }

  group('좁은 폭 (LayoutBuilder가 Column 분기를 탄다)', () {
    for (final width in [320.0, 360.0]) {
      for (final entry in themes.entries) {
        testWidgets(
          'width=$width theme=${entry.key}: 오버플로 없음, 날짜 필드 표시',
          (tester) async {
            setSurface(tester, width);
            await tester.pumpWidget(buildDialog(theme: entry.value));
            await tester.pump();

            expect(tester.takeException(), isNull);
            expect(find.text('Start date'), findsOneWidget);
            expect(find.text('Due date'), findsOneWidget);
          },
        );
      }
    }
  });

  group('넓은 폭 (LayoutBuilder가 Row 분기를 탄다)', () {
    for (final entry in themes.entries) {
      testWidgets(
        '1440px theme=${entry.key}: 오버플로 없음, 날짜 필드 표시',
        (tester) async {
          setSurface(tester, 1440);
          await tester.pumpWidget(buildDialog(theme: entry.value));
          await tester.pump();

          expect(tester.takeException(), isNull);
          expect(find.text('Start date'), findsOneWidget);
          expect(find.text('Due date'), findsOneWidget);
        },
      );
    }
  });

  testWidgets(
    '양쪽 날짜가 있는 기존 태스크를 편집: 오버플로 없음, yyyy-MM-dd 포맷 표시',
    (tester) async {
      setSurface(tester, 1440);
      final task = Task(
        id: 't1',
        title: 'Existing task',
        status: TaskStatus.inProgress,
        boardId: 'b1',
        startDate: DateTime(2026, 10, 1),
        dueDate: DateTime(2026, 10, 15),
        createdAt: DateTime(2026, 9, 1),
      );
      await tester.pumpWidget(buildDialog(task: task, theme: AppTheme.lightTheme));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('2026-10-01'), findsOneWidget);
      expect(find.text('2026-10-15'), findsOneWidget);
    },
  );

  group('보드 선택기', () {
    testWidgets('boardOptions가 비어 있으면(기본값) 선택기가 없고 드롭다운은 Status 하나뿐이다',
        (tester) async {
      setSurface(tester, 1440);
      await tester.pumpWidget(buildDialog(theme: AppTheme.lightTheme));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Board'), findsNothing);
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
      expect(find.byType(DropdownButtonFormField<TaskStatus>), findsOneWidget);
    });

    testWidgets(
        'Add 흐름: boardOptions가 있으면 선택기가 뜨고 첫 옵션이 기본값이며, 바꾸지 않고 Save하면 그 id가 저장된다',
        (tester) async {
      setSurface(tester, 1440);
      const options = [
        (id: 'b1', name: 'Board One'),
        (id: 'b2', name: 'Board Two'),
      ];

      Task? saved;
      await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                saved = await showDialog<Task>(
                  context: context,
                  builder: (context) => const TaskDialog(
                    initialStatus: TaskStatus.backlog,
                    boardId: 'fallback',
                    boardOptions: options,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Board'), findsOneWidget);
      expect(find.text('Board One'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'New task');

      final saveButton = find.widgetWithText(FilledButton, 'Add');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.boardId, 'b1');
    });

    testWidgets('Add 흐름: 두 번째 옵션을 고르고 Save하면 그 옵션의 id가 저장된다',
        (tester) async {
      setSurface(tester, 1440);
      const options = [
        (id: 'b1', name: 'Board One'),
        (id: 'b2', name: 'Board Two'),
      ];

      Task? saved;
      await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                saved = await showDialog<Task>(
                  context: context,
                  builder: (context) => const TaskDialog(
                    initialStatus: TaskStatus.backlog,
                    boardId: 'fallback',
                    boardOptions: options,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'New task 2');
      // 포커스가 잡히면 Flutter가 그 필드를 보이게 하는 스크롤을 예약한다.
      // 여기서 끝내 주지 않으면 아래 ensureVisible이 내려간 직후에 그
      // 스크롤이 실행돼 다시 위로 올라간다.
      await tester.pumpAndSettle();

      // 액션바가 고정된 뒤로 내용 영역이 그만큼 줄어, 선택기가 스크롤
      // 아래에 놓일 수 있다. 실제 앱에서도 내려서 누른다.
      await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      // 드롭다운 메뉴가 열리면 선택지 텍스트가 메뉴 안에도 하나 더 생긴다 —
      // 마지막(메뉴 쪽) 'Board Two'를 고른다.
      await tester.tap(find.text('Board Two').last);
      await tester.pumpAndSettle();

      final saveButton = find.widgetWithText(FilledButton, 'Add');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.boardId, 'b2');
    });

    testWidgets(
        'Edit 흐름: 태스크의 현재 보드가 boardOptions.first가 아니면 선택기 초깃값은 그 태스크의 보드다(D-l, 조용히 안 바뀜)',
        (tester) async {
      setSurface(tester, 1440);
      const options = [
        (id: 'b1', name: 'Board One'),
        (id: 'b2', name: 'Board Two'),
      ];
      final task = Task(
        id: 't1',
        title: 'Existing task',
        status: TaskStatus.backlog,
        boardId: 'b2',
        createdAt: DateTime(2026, 9, 1),
      );

      await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        theme: AppTheme.lightTheme,
        home: TaskDialog(
          task: task,
          initialStatus: TaskStatus.backlog,
          boardId: 'fallback',
          boardOptions: options,
        ),
      ));
      await tester.pump();

      expect(tester.takeException(), isNull);
      // 선택기의 현재 표시값이 'Board Two'(=task.boardId)여야 한다 — 열자마자
      // 첫 옵션('Board One')으로 조용히 바뀌면 안 된다.
      final dropdown = tester.widget<DropdownButtonFormField<String>>(
        find.byType(DropdownButtonFormField<String>),
      );
      expect(dropdown.initialValue, 'b2');
    });

    testWidgets('Edit 흐름: 선택기에서 다른 보드를 고르고 Save하면 그 보드로 바뀐다(D-l)',
        (tester) async {
      setSurface(tester, 1440);
      const options = [
        (id: 'b1', name: 'Board One'),
        (id: 'b2', name: 'Board Two'),
      ];
      final task = Task(
        id: 't1',
        title: 'Existing task',
        status: TaskStatus.backlog,
        boardId: 'b2',
        createdAt: DateTime(2026, 9, 1),
      );

      Task? saved;
      await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                saved = await showDialog<Task>(
                  context: context,
                  builder: (context) => TaskDialog(
                    task: task,
                    initialStatus: TaskStatus.backlog,
                    boardId: 'fallback',
                    boardOptions: options,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      // 액션바가 고정된 뒤로 내용 영역이 그만큼 줄어, 선택기가 스크롤
      // 아래에 놓일 수 있다. 실제 앱에서도 내려서 누른다.
      await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      // 드롭다운 메뉴가 열리면 선택지 텍스트가 메뉴 안에도 하나 더 생긴다 —
      // 마지막(메뉴 쪽) 'Board One'을 고른다.
      await tester.tap(find.text('Board One').last);
      await tester.pumpAndSettle();

      final saveButton = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.boardId, 'b1');
    });

    testWidgets(
        'Edit 흐름: boardOptions가 비어 있으면(단일 보드 칸반 호출부) 선택기가 없고 저장된 boardId는 바뀌지 않는다(D-k 회귀 가드)',
        (tester) async {
      setSurface(tester, 1440);
      final task = Task(
        id: 't1',
        title: 'Existing task',
        status: TaskStatus.backlog,
        boardId: 'b1',
        createdAt: DateTime(2026, 9, 1),
      );

      Task? saved;
      await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                saved = await showDialog<Task>(
                  context: context,
                  builder: (context) => TaskDialog(
                    task: task,
                    initialStatus: TaskStatus.backlog,
                    boardId: 'b1',
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Board'), findsNothing);
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);

      final saveButton = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.boardId, task.boardId);
    });
  });

  testWidgets(
    '널 변이 트랩: 기존 태스크의 날짜가 둘 다 null이면 initial*Date가 있어도 그대로 null로 남는다',
    (tester) async {
      setSurface(tester, 1440);
      final task = Task(
        id: 't1',
        title: 'No dates yet',
        status: TaskStatus.backlog,
        boardId: 'b1',
        createdAt: DateTime(2026, 9, 1),
      );

      await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        theme: AppTheme.lightTheme,
        home: TaskDialog(
          task: task,
          initialStatus: TaskStatus.backlog,
          boardId: 'b1',
          initialStartDate: DateTime(2026, 10, 20),
          initialDueDate: DateTime(2026, 10, 25),
        ),
      ));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Not set'), findsNWidgets(2));
      expect(find.text('2026-10-20'), findsNothing);
      expect(find.text('2026-10-25'), findsNothing);
    },
  );

  testWidgets(
    'Add 흐름 prefill: initialStartDate/initialDueDate가 날짜 필드에 yyyy-MM-dd로 표시된다',
    (tester) async {
      setSurface(tester, 1440);

      await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
        theme: AppTheme.lightTheme,
        home: TaskDialog(
          initialStatus: TaskStatus.backlog,
          boardId: 'b1',
          initialStartDate: DateTime(2026, 10, 20),
          initialDueDate: DateTime(2026, 10, 25),
        ),
      ));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('2026-10-20'), findsOneWidget);
      expect(find.text('2026-10-25'), findsOneWidget);
    },
  );

  testWidgets(
    'due < start인 기존 태스크로 Save를 누르면 날짜 오류가 뜨고, 320px에서도 오버플로 없음',
    (tester) async {
      // showDatePicker를 구동해 날짜를 다시 고르게 하는 대신, 생성 시점부터
      // due < start인 Task로 다이얼로그를 띄운다. _TaskDialogState.initState가
      // widget.task의 startDate/dueDate를 그대로 받아오므로, Save를 한 번만
      // 눌러도 _save()의 유효성 검사(due.isBefore(start))가 바로 걸린다 —
      // 피커 UI를 조작하는 것보다 훨씬 안정적으로 같은 분기를 재현한다.
      setSurface(tester, 320);
      final task = Task(
        id: 't1',
        title: 'Broken range',
        status: TaskStatus.backlog,
        boardId: 'b1',
        startDate: DateTime(2026, 10, 15),
        dueDate: DateTime(2026, 10, 1),
        createdAt: DateTime(2026, 9, 1),
      );
      await tester.pumpWidget(buildDialog(task: task, theme: AppTheme.lightTheme));
      await tester.pump();

      // 320px에서는 다이얼로그 내용이 뷰포트보다 길어 Save가 스크롤 밖에
      // 있다. 실제 앱에서도 SingleChildScrollView로 내려서 누르므로,
      // 테스트도 먼저 스크롤해 보이게 만든다.
      final saveButton = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(saveButton);
      await tester.pump();

      await tester.tap(saveButton);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(
        find.text('Due date must not be before the start date'),
        findsOneWidget,
      );
    },
  );

  group('낮은 창 높이 — 액션 버튼은 스크롤 밖으로 밀려나면 안 된다', () {
    // macOS 앱을 800x632로 띄우고 카드를 열었을 때 Save/Cancel이 보이지
    // 않았다. 다이얼로그는 화면 안에 들어와 있었는데, 버튼이
    // SingleChildScrollView **안에** 있어서 내용과 함께 아래로 밀려난
    // 것이다. 스크롤하면 닿기는 하지만, 스크롤해야 한다는 걸 모르면
    // 저장할 방법이 없어 보인다.
    //
    // 기존 테스트가 전부 height=800으로만 돌아서 이 경로를 한 번도 지나지
    // 않았다.
    const height = 500.0;

    Future<ScrollPosition> pumpShort(WidgetTester tester, {Task? task}) async {
      setSurface(tester, 900, height: height);
      await tester.pumpWidget(buildDialog(task: task, theme: AppTheme.darkTheme));
      await tester.pump();

      final scrollView = find.byType(SingleChildScrollView);
      expect(scrollView, findsOneWidget, reason: '내용 스크롤 영역이 하나여야 한다');
      // TextField도 내부에 Scrollable을 갖고 있으므로 가장 바깥 것을 집는다.
      final position = tester
          .state<ScrollableState>(
            find
                .descendant(of: scrollView, matching: find.byType(Scrollable))
                .first,
          )
          .position;
      // 비공허성: 이 높이에서 내용이 실제로 넘쳐야 단정에 뜻이 있다.
      expect(
        position.maxScrollExtent,
        greaterThan(0),
        reason: '내용이 넘치지 않으면 "버튼이 밀려나지 않는다"가 공짜로 '
            '통과한다 — 높이를 더 줄여라',
      );
      return position;
    }

    testWidgets('Save와 Cancel이 스크롤 없이 화면 안에 보인다', (tester) async {
      final task = Task(
        id: 't1',
        title: 'Existing',
        status: TaskStatus.backlog,
        boardId: 'b1',
        createdAt: DateTime(2026, 9, 1),
      );
      await pumpShort(tester, task: task);

      expect(tester.takeException(), isNull);

      final buttons = {
        'Save': find.widgetWithText(FilledButton, 'Save'),
        'Cancel': find.widgetWithText(TextButton, 'Cancel'),
      };
      for (final entry in buttons.entries) {
        final rect = tester.getRect(entry.value);
        expect(
          rect.bottom,
          lessThanOrEqualTo(height),
          reason: '${entry.key}의 아래쪽이 화면 밖이다 '
              '(bottom=${rect.bottom}, 화면=$height)',
        );
        expect(rect.top, greaterThanOrEqualTo(0.0));
      }
    });

    testWidgets('내용을 끝까지 스크롤해도 버튼은 제자리에 있다', (tester) async {
      final position = await pumpShort(tester);

      final before = tester.getRect(find.widgetWithText(FilledButton, 'Add'));

      position.jumpTo(position.maxScrollExtent);
      await tester.pump();

      expect(
        tester.getRect(find.widgetWithText(FilledButton, 'Add')),
        before,
        reason: '버튼이 내용과 함께 움직였다 — 스크롤 영역 안에 있다는 뜻이다',
      );
    });

    testWidgets('제목도 스크롤에 밀려나지 않는다', (tester) async {
      final position = await pumpShort(tester);

      final before = tester.getRect(find.text('Add Task'));
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();

      expect(tester.getRect(find.text('Add Task')), before);
    });

    testWidgets('넘치는 내용은 여전히 스크롤로 닿는다', (tester) async {
      final position = await pumpShort(tester);

      position.jumpTo(position.maxScrollExtent);
      await tester.pump();

      expect(tester.takeException(), isNull);
      // 맨 아래 필드가 보이는 자리까지 왔다.
      expect(tester.getRect(find.text('Due date')).bottom,
          lessThanOrEqualTo(height));
    });
  });
}
