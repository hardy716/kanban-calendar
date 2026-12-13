import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/themes/theme.dart';
import 'package:kanban_board/domain/models/task/recurrence.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/ui/task/widgets/task_dialog.dart';

import '../../helpers/localized.dart';

/// 매뉴얼 QA 체크리스트 Task 9의 리사이즈/오버플로 확인 단계를 자동화한다. TaskDialog는
/// LayoutBuilder로 좁은 폭에서 Column, 넓은 폭에서 Row로 날짜 필드를
/// 배치하므로 양쪽 분기를 모두 넓힌다.
void main() {
  void setSurface(WidgetTester tester, double width, {double height = 800}) {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  final themes = {'light': AppTheme.lightTheme, 'dark': AppTheme.darkTheme};

  Widget buildDialog({Task? task, required ThemeData theme, Locale? locale}) {
    return MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: locale ?? testLocale,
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

  group('날짜 칸 표기', () {
    // 이 자리는 한때 연·월·일을 손으로 이어 붙여 `2026-10-01`을 냈다. 숫자뿐이라
    // 번역 테스트에 걸리지 않은 채 앱 안에서 혼자 다른 표기로 남아 있었다 —
    // 바로 옆 날짜 선택기는 같은 날을 "10월 1일"이라고 말한다.
    //
    // `date_labels_test.dart`가 포맷 함수 자체를 두 언어로 본다. 여기서 보는
    // 것은 **배선**이다: 다이얼로그가 지금 그려지는 로케일을 그 함수에
    // 넘기는가. 로케일을 넘기지 않아도 영어 기대는 통과하므로, 한국어 쪽이
    // 이 테스트의 존재 이유다.
    final task = Task(
      id: 't1',
      title: 'Existing task',
      status: TaskStatus.inProgress,
      boardId: 'b1',
      startDate: DateTime(2026, 10, 1),
      dueDate: DateTime(2026, 10, 15),
      createdAt: DateTime(2026, 9, 1),
    );

    testWidgets('영어: 오버플로 없이 로케일 표기로 뜬다', (tester) async {
      setSurface(tester, 1440);
      await tester.pumpWidget(buildDialog(task: task, theme: AppTheme.lightTheme));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('10/1/2026'), findsOneWidget);
      expect(find.text('10/15/2026'), findsOneWidget);
    });

    testWidgets('한국어: 같은 값이 한국어 표기로 뜬다', (tester) async {
      setSurface(tester, 1440);
      await tester.pumpWidget(buildDialog(
        task: task,
        theme: AppTheme.lightTheme,
        locale: const Locale('ko'),
      ));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('2026. 10. 1.'), findsOneWidget);
      expect(find.text('2026. 10. 15.'), findsOneWidget);
      // 옛 표기가 남아 있으면 여기서 걸린다.
      expect(find.text('2026-10-01'), findsNothing);
    });

    // 좁은 폭에서 **한 줄에 들어가는지**는 여기서 보지 않는다. 위젯 테스트의
    // 기본 폰트는 글리프마다 정사각형이라 글자 수만 재는 셈이고, 그 자로는
    // 옛 표기 `2026-10-15`조차 넘친다고 나온다. 실제 Pretendard로 재는 일은
    // `task_dialog_date_fit_test.dart`가 맡는다.
  });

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
      expect(find.text('10/20/2026'), findsNothing);
      expect(find.text('10/25/2026'), findsNothing);
    },
  );

  testWidgets(
    'Add 흐름 prefill: initialStartDate/initialDueDate가 날짜 필드에 로케일 표기로 뜬다',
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
      expect(find.text('10/20/2026'), findsOneWidget);
      expect(find.text('10/25/2026'), findsOneWidget);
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

  group('낮은 창 높이', () {
    // 두 가지 걱정이 겹쳐 있는 자리다.
    //
    // 하나(옛것): macOS 앱을 800x632로 띄우고 카드를 열었을 때 Save/Cancel이
    // 보이지 않았다. 버튼이 `SingleChildScrollView` **안에** 있어서 내용과
    // 함께 아래로 밀려난 것이다. 제목/액션은 고정, 내용만 스크롤 — 그
    // 구조를 여기서 지킨다.
    //
    // 둘(새것): 이제 창이 낮으면 **설명 칸이 줄어** 내용이 뷰포트 안에
    // 들어간다(iOS QA 결함 4의 수정). 그래서 500에서는 스크롤이 아예 생기지
    // 않는다. 옛 테스트는 그 높이에서 `maxScrollExtent > 0`을 비공허성
    // 가드로 썼고, 그 전제가 바뀌었다. 두 높이로 나눠 각각을 본다.
    //
    //   500 — 설명이 눌리지만 아직 다 들어간다. 스크롤 없음.
    //   380 — 설명이 한 줄 바닥(56)까지 눌려도 모자란다. 스크롤 폴백 작동.

    Future<void> pumpAt(WidgetTester tester, double height, {Task? task}) async {
      setSurface(tester, 900, height: height);
      await tester.pumpWidget(buildDialog(task: task, theme: AppTheme.darkTheme));
      await tester.pump();
    }

    /// 내용 영역의 스크롤 위치. `TextField`도 제 안에 [Scrollable]을 갖고
    /// 있으므로 가장 바깥 것을 집는다.
    ScrollPosition contentScroll(WidgetTester tester) {
      final scrollView = find.byType(SingleChildScrollView);
      expect(scrollView, findsOneWidget, reason: '내용 스크롤 영역이 하나여야 한다');
      return tester
          .state<ScrollableState>(
            find.descendant(of: scrollView, matching: find.byType(Scrollable)).first,
          )
          .position;
    }

    double descriptionHeight(WidgetTester tester) =>
        tester.getRect(find.byType(TextField).at(1)).height;

    group('500 — 설명이 줄어 내용이 다 들어간다', () {
      testWidgets('스크롤이 생기지 않는다', (tester) async {
        await pumpAt(tester, 500);

        expect(tester.takeException(), isNull);
        expect(contentScroll(tester).maxScrollExtent, 0.0,
            reason: '설명이 줄어 들어가야 하는데 내용이 넘쳤다');
      });

      testWidgets('비공허성: 설명이 실제로 눌려 있다', (tester) async {
        // 이 높이에서 설명이 넉넉하면 위 단정은 "원래 여유가 있다"는
        // 이유로 공짜로 통과한다. 높은 창과 비교해 실제로 줄었는지 본다.
        await pumpAt(tester, 500);
        final squeezed = descriptionHeight(tester);

        await pumpAt(tester, 900);
        final roomy = descriptionHeight(tester);

        expect(squeezed, lessThan(roomy),
            reason: '낮은 창에서도 설명이 그대로다 — 창이 눌린 상태가 아니다');
      });

      testWidgets('Save와 Cancel이 화면 안에 보인다', (tester) async {
        await pumpAt(
          tester,
          500,
          task: Task(
            id: 't1',
            title: 'Existing',
            status: TaskStatus.backlog,
            boardId: 'b1',
            createdAt: DateTime(2026, 9, 1),
          ),
        );

        expect(tester.takeException(), isNull);

        for (final entry in {
          'Save': find.widgetWithText(FilledButton, 'Save'),
          'Cancel': find.widgetWithText(TextButton, 'Cancel'),
        }.entries) {
          final rect = tester.getRect(entry.value);
          expect(rect.bottom, lessThanOrEqualTo(500.0),
              reason: '${entry.key}의 아래쪽이 화면 밖이다 (bottom=${rect.bottom})');
          expect(rect.top, greaterThanOrEqualTo(0.0));
        }
      });
    });

    group('380 — 설명이 바닥까지 눌려도 모자라 스크롤로 넘어간다', () {
      testWidgets('비공허성: 이 높이에서는 실제로 넘친다', (tester) async {
        await pumpAt(tester, 380);

        expect(contentScroll(tester).maxScrollExtent, greaterThan(0),
            reason: '내용이 넘치지 않으면 아래 단정들이 공짜로 통과한다 — '
                '높이를 더 줄여라');
      });

      testWidgets('내용을 끝까지 스크롤해도 버튼은 제자리에 있다', (tester) async {
        await pumpAt(tester, 380);
        final position = contentScroll(tester);

        final before = tester.getRect(find.widgetWithText(FilledButton, 'Add'));
        position.jumpTo(position.maxScrollExtent);
        await tester.pump();

        expect(tester.getRect(find.widgetWithText(FilledButton, 'Add')), before,
            reason: '버튼이 내용과 함께 움직였다 — 스크롤 영역 안에 있다는 뜻이다');
      });

      testWidgets('제목도 스크롤에 밀려나지 않는다', (tester) async {
        await pumpAt(tester, 380);
        final position = contentScroll(tester);

        final before = tester.getRect(find.text('Add Task'));
        position.jumpTo(position.maxScrollExtent);
        await tester.pump();

        expect(tester.getRect(find.text('Add Task')), before);
      });

      testWidgets('넘치는 내용은 스크롤로 닿는다', (tester) async {
        await pumpAt(tester, 380);
        final position = contentScroll(tester);

        position.jumpTo(position.maxScrollExtent);
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(tester.getRect(find.text('Due date')).bottom,
            lessThanOrEqualTo(380.0));
      });
    });
  });

  group('마감일을 지운 뒤 반복이 걸린 태스크를 저장하면', () {
    // 계획서는 이 경로를 말하지 않는다. RecurrenceField 자체는 규칙 1(마감일
    // 없으면 반복을 고를 수 없다)을 지키지만, 그것은 **그 순간의 조작**만
    // 막는다 — 이미 반복이 걸려 있던 TaskDialog의 `_recurrence` 상태를
    // 마감일을 지운다고 자동으로 비워주지는 않는다. 그래서 "반복을 걸어
    // 두고 나중에 마감일만 지우면" 저장되는 태스크가 recurrence는 가진 채
    // dueDate만 null인, 전진 엔진이 다시는 건드리지 않는 조합이 될 수
    // 있다 — 정확히 규칙 1이 막으려던 침묵하는 실패다.
    //
    // 고치지 않고 **있는 그대로** 기록한다 — 지시에 따라 고치기 전에
    // 보고한다.
    testWidgets(
        '현재 동작: 저장된 태스크가 dueDate==null인데 recurrence는 그대로 남는다',
        (tester) async {
      final task = Task(
        id: 't-stale-recurrence',
        title: 'Weekly standup',
        status: TaskStatus.backlog,
        boardId: 'b1',
        dueDate: DateTime(2026, 12, 16), // 수요일
        createdAt: DateTime(2026, 9, 1),
        recurrence: const Recurrence.weekly(weekdays: {DateTime.wednesday}),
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

      // 반복을 걸어 뒀던 태스크를 열었으니 RecurrenceField는 이미 상호작용
      // 가능한 상태(마감일이 있다)다 — 요일 칩과 "요일을 하나 이상
      // 고르세요" 문구가 보여야 regression이 아니다.
      expect(find.text('Pick at least one weekday'), findsOneWidget);

      // 마감일의 clear 아이콘을 누른다. startDate가 없어 clear 아이콘은
      // 이것 하나뿐이다.
      await tester.tap(find.byTooltip('Clear'));
      await tester.pumpAndSettle();

      // 마감일이 사라졌으니 RecurrenceField는 다시 비활성 상태로 돌아가고
      // 그 이유가 보여야 한다 — 규칙 1은 여기까지는 지킨다.
      expect(find.text('A due date is required to repeat'), findsOneWidget);

      final saveButton = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.dueDate, isNull);
      // 바로 이 줄이 관찰된 현재 동작이다 — recurrence가 지워지지 않았다.
      expect(saved!.recurrence, isNotNull,
          reason: '마감일을 지워도 TaskDialog의 _recurrence 상태는 자동으로 '
              '비워지지 않는다. 저장된 태스크는 recurrence != null인데 '
              'dueDate == null이라, 전진 엔진이 다시는 이 시리즈를 '
              '건드리지 않는다 — 규칙 1이 막으려던 침묵하는 실패와 같은 '
              '모양이다.');
    });
  });
}
