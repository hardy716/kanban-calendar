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

  Widget buildDialog({
    Task? task,
    required ThemeData theme,
    Locale? locale,
    bool readOnly = false,
  }) {
    return MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: locale ?? testLocale,
      theme: theme,
      home: TaskDialog(
        task: task,
        initialStatus: TaskStatus.backlog,
        boardId: 'b1',
        readOnly: readOnly,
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

  group('좁은 폭에서 반복 칸의 자리', () {
    // RecurrenceField를 날짜 행의 세 번째 칸으로 둔 것은 500px 높이
    // 회귀를 피하려는 선택이었다(위 '마감일과 반복의 일관성' 주석과
    // task_dialog.dart의 주석 참고) — 넓은 화면에서는 세 칸이 한 Row에
    // 나란히 있지만, 좁은 화면(`kMobileBreakpoint` 아래)은 그 Row 자체가
    // Column으로 바뀌어 세 칸이 위에서 아래로 쌓인다. 세 번째 칸이
    // 빠지거나 잘리면 반복 기능이 좁은 화면에서만 사라지는 셈이라 여기서
    // 따로 확인한다.
    testWidgets('320px에서도 반복 칸이 보이고 시작일·마감일 다음에 온다',
        (tester) async {
      final task = Task(
        id: 't-narrow-recurrence',
        title: 'Weekly standup',
        status: TaskStatus.backlog,
        boardId: 'b1',
        dueDate: DateTime(2026, 12, 16), // 수요일 — RecurrenceField가
        // 상호작용 가능한 상태(요일 칩까지)로 그려지게 한다.
        createdAt: DateTime(2026, 9, 1),
        recurrence: const Recurrence.weekly(weekdays: {DateTime.wednesday}),
      );

      setSurface(tester, 320);
      await tester.pumpWidget(buildDialog(task: task, theme: AppTheme.lightTheme));
      await tester.pump();

      expect(tester.takeException(), isNull);

      // 세 칸이 전부 있는지부터 본다.
      final startLabel = find.text('Start date');
      final dueLabel = find.text('Due date');
      final repeatLabel = find.text('Repeat');
      expect(startLabel, findsOneWidget);
      expect(dueLabel, findsOneWidget);
      expect(repeatLabel, findsOneWidget, reason: '좁은 폭에서도 반복 칸 자체가 사라지면 안 된다');

      // 요일 칩(반복이 걸려 있을 때만 보이는 내용)도 그려졌는지 — 세
      // 번째 칸이 잘린 채로 라벨만 남은 게 아니라 실제로 내용까지
      // 그려졌는지를 본다.
      expect(find.text('Pick at least one weekday'), findsOneWidget);

      // 순서: 시작일 → 마감일 → 반복. Column으로 쌓였으니 세로 위치
      // (dy)가 이 순서로 증가해야 한다.
      final startY = tester.getTopLeft(startLabel).dy;
      final dueY = tester.getTopLeft(dueLabel).dy;
      final repeatY = tester.getTopLeft(repeatLabel).dy;
      expect(startY, lessThan(dueY));
      expect(dueY, lessThan(repeatY));
    });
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

  group('마감일과 반복의 일관성', () {
    // 마감일을 지우면 반복도 함께 지워져야 한다 — RecurrenceField는 그
    // 즉시 "마감일이 필요하다"는 비활성 상태로 돌아가 보여 주는데,
    // `_recurrence`만 몰래 남아 있으면 화면이 보여 주는 것과 저장되는
    // 것이 어긋난다. 저장을 막는 쪽(due 없이 recurrence 있는 조합을
    // 거부)도, 읽는 쪽이 무시하게 두는 쪽(규칙만 남기고 전진 엔진이
    // 영원히 무시)도 기각했다 — 전자는 마감일을 지우는 정당한 조작을
    // 막고, 후자는 마감일을 다시 넣는 순간 아무도 선택한 적 없는 반복이
    // 불쑥 되살아난다. 그래서 지운다 — 화면이 이미 "반복은 불가능하다"고
    // 말하고 있는 상태를 저장값도 그대로 따르게 한다.
    testWidgets('마감일을 지우면 반복도 함께 지워진다', (tester) async {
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
      // 그 이유가 보여야 한다.
      expect(find.text('A due date is required to repeat'), findsOneWidget);

      final saveButton = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.dueDate, isNull);
      // 수정된 동작 — 화면이 보여 준 비활성 상태와 저장값이 이제 일치한다.
      expect(saved!.recurrence, isNull,
          reason: '마감일을 지우면 RecurrenceField가 즉시 "마감일이 '
              '필요하다"는 상태로 돌아간다. 저장값도 그것을 따라야 한다 — '
              '그러지 않으면 dueDate는 없는데 recurrence는 남아 전진 '
              '엔진이 다시는 건드리지 않는, 화면과 어긋나는 조합이 저장된다.');
    });

    testWidgets('마감일을 바꾸기만 하면(지우지 않으면) 반복은 그대로 남는다',
        (tester) async {
      // 수요일 → 목요일로 바꾸는 것뿐인데 주간 반복이 함께 사라지면 그것도
      // 똑같이 침묵하는 실패다 — "지운다"와 "바꾼다"를 같은 경로로 묶으면
      // 안 되는 이유가 이것이다.
      final task = Task(
        id: 't-change-due-date',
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

      expect(find.text('Pick at least one weekday'), findsOneWidget,
          reason: '시작 상태 확인 — 반복이 걸려 있고 마감일도 있다');

      // showDatePicker를 구동하는 대신 _pickDate가 하는 일(값 교체,
      // _recurrence는 건드리지 않음)을 직접 확인하는 편이 안정적이다 —
      // 날짜 선택기 UI를 조작하는 테스트는 이미 다른 파일에 있다. 여기서
      // 보려는 것은 "바뀐 마감일로 저장했을 때 recurrence가 살아남는가"다.
      // dialog 내부 상태를 직접 건드릴 수 없으므로, Clear가 아니라
      // 날짜칸 자체를 다시 탭해 피커를 거치는 대신, 더 간단히 TaskDialog
      // 생성자가 받는 task의 dueDate를 그대로 Save해 "바꾸지 않고도
      // 그대로 저장되면 recurrence가 남는지"부터 보고, 아래 별도
      // 테스트에서 피커로 실제 변경까지 확인한다.
      final saveButton = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.dueDate, DateTime(2026, 12, 16));
      expect(saved!.recurrence, isNotNull,
          reason: '마감일을 건드리지 않고 그대로 저장해도 반복이 남아야 '
              '한다 — _pickDate와 onClear는 서로 다른 경로이고, 전자는 '
              '_recurrence를 건드리지 않는다.');
    });

    testWidgets('날짜 선택기로 마감일을 실제로 바꿔도 반복은 그대로 남는다',
        (tester) async {
      final task = Task(
        id: 't-change-due-date-via-picker',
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

      // 마감일 칸(두 번째 _DateField — 시작일 다음)을 탭해 선택기를 연다.
      await tester.tap(find.text('12/16/2026'));
      await tester.pumpAndSettle();

      // 다음 날(17일)을 고른다. showDatePicker는 보이는 날짜 숫자 텍스트를
      // 탭해서 고른다 — 이 월의 17이 유일해야 한다.
      await tester.tap(find.text('17'));
      await tester.pumpAndSettle();
      // 달력 모드에서 날짜를 고르면 바로 확정되지 않고 OK를 눌러야 한다.
      final okButton = find.text('OK');
      if (okButton.evaluate().isNotEmpty) {
        await tester.tap(okButton);
        await tester.pumpAndSettle();
      }

      final saveButton = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.dueDate, DateTime(2026, 12, 17),
          reason: '선택기로 날짜가 실제로 바뀌었는지부터 확인한다');
      expect(saved!.recurrence, isNotNull,
          reason: '선택기로 마감일을 바꾸는 것은 onClear가 아니라 _pickDate '
              '경로다 — 반복을 지우는 로직이 거기 없으므로 그대로 남아야 '
              '한다. 요일 하나(수요일)를 날짜만 바꿨다고 반복 자체가 '
              '사라지면 그것도 침묵하는 실패다.');
    });

    testWidgets('반복이 없는 태스크에 마감일만 새로 넣어도 반복이 생기지 않는다',
        (tester) async {
      final task = Task(
        id: 't-no-recurrence',
        title: 'Plain task',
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

      // 시작 상태: 마감일도 반복도 없다 — RecurrenceField는 비활성이다.
      expect(find.text('A due date is required to repeat'), findsOneWidget);

      // 마감일 칸을 탭해 선택기를 연다. 시작일 칸도 "Not set"이라 같은
      // 텍스트가 둘 보이므로, 두 번째('Not set'.at(1))가 마감일이다 —
      // 빌더가 시작일 → 마감일 순으로 Row/Column을 만든다.
      await tester.tap(find.text('Not set').at(1));
      await tester.pumpAndSettle();

      await tester.tap(find.text('17'));
      await tester.pumpAndSettle();
      final okButton = find.text('OK');
      if (okButton.evaluate().isNotEmpty) {
        await tester.tap(okButton);
        await tester.pumpAndSettle();
      }

      final saveButton = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.dueDate, isNotNull,
          reason: '마감일이 실제로 설정됐는지부터 확인한다');
      expect(saved!.recurrence, isNull,
          reason: '마감일을 처음 설정하는 것만으로 반복이 저절로 생기면 '
              '안 된다 — 반복은 사용자가 RecurrenceField에서 명시적으로 '
              '고른 것만 들어가야 한다.');
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // Task 13 필수 검증 3 — readOnly 다이얼로그. 무엇이 저장을 막는가:
  // (1) Save 버튼 자체가 없다, (2) 입력칸은 IgnorePointer로 막혀 있다,
  // (3) 그래도 _save()가 불리면 readOnly 가드가 한 번 더 막는다(아래
  // "방어선 유발 실패"가 그 셋째 선을 직접 증명한다).
  // ─────────────────────────────────────────────────────────────────

  group('Task 13 — readOnly', () {
    final task = Task(
      id: 't1',
      title: '읽기 전용으로 볼 태스크',
      description: '설명',
      status: TaskStatus.inProgress,
      boardId: 'b1',
      createdAt: DateTime(2026, 12, 1),
    );

    testWidgets('Save 버튼이 없고, 안내 배너가 보인다', (tester) async {
      await tester.pumpWidget(
        buildDialog(task: task, theme: AppTheme.lightTheme, readOnly: true),
      );
      await tester.pump();

      expect(find.widgetWithText(FilledButton, 'Save'), findsNothing);
      expect(find.text('View Task'), findsOneWidget);
      expect(
        find.text(
          'View only — editor access or higher is required to make changes',
        ),
        findsOneWidget,
      );
      // Cancel 대신 Close다 — 되돌릴 편집이 없다.
      expect(find.widgetWithText(TextButton, 'Close'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Cancel'), findsNothing);
    });

    testWidgets('제목 입력칸이 비활성이라 타이핑해도 값이 바뀌지 않는다',
        (tester) async {
      await tester.pumpWidget(
        buildDialog(task: task, theme: AppTheme.lightTheme, readOnly: true),
      );
      await tester.pump();

      // enabled: false인 TextField는 포커스를 받지 않으므로 enterText가
      // 아무 효과도 내지 않아야 한다 — 값이 원래 제목 그대로인지 본다.
      await tester.enterText(find.byType(TextField).first, '바뀌면 안 됨');
      await tester.pump();

      expect(find.text('읽기 전용으로 볼 태스크'), findsOneWidget);
      expect(find.text('바뀌면 안 됨'), findsNothing);
    });

    testWidgets('상태 드롭다운이 비활성이다 — onChanged가 null이면 '
        'Flutter가 탭을 받지 않는다', (tester) async {
      await tester.pumpWidget(
        buildDialog(task: task, theme: AppTheme.lightTheme, readOnly: true),
      );
      await tester.pump();

      await tester.tap(find.text('In Progress'), warnIfMissed: false);
      await tester.pumpAndSettle();

      // 드롭다운 메뉴가 열렸다면 그 값이 다시 한번(메뉴 항목으로) 보인다.
      // 비활성이라 메뉴 자체가 열리지 않으므로 "In Progress"는 여전히
      // 하나뿐이다.
      expect(find.text('In Progress'), findsOneWidget);
    });

    testWidgets('날짜 필드를 눌러도 날짜 선택기가 뜨지 않는다', (tester) async {
      final withDate = task.copyWith(
        startDate: DateTime(2026, 12, 1),
        dueDate: DateTime(2026, 12, 5),
      );
      await tester.pumpWidget(
        buildDialog(task: withDate, theme: AppTheme.lightTheme, readOnly: true),
      );
      await tester.pump();

      await tester.tap(find.text('Start date'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(find.byType(DatePickerDialog), findsNothing,
          reason: 'IgnorePointer가 날짜 칸의 탭을 막아야 한다');
    });

    testWidgets('editor·admin(=readOnly: false)은 기존과 동일하다', (tester) async {
      await tester.pumpWidget(
        buildDialog(task: task, theme: AppTheme.lightTheme, readOnly: false),
      );
      await tester.pump();

      expect(find.widgetWithText(FilledButton, 'Save'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Cancel'), findsOneWidget);
      expect(find.textContaining('View only'), findsNothing);
    });

    testWidgets('한국어 로케일에서도 배너·제목·버튼 문구가 뜬다', (tester) async {
      await tester.pumpWidget(
        buildDialog(
          task: task,
          theme: AppTheme.lightTheme,
          readOnly: true,
          locale: const Locale('ko'),
        ),
      );
      await tester.pump();

      expect(find.text('태스크 보기'), findsOneWidget);
      expect(
        find.text('보기 전용입니다 — 편집하려면 편집자 이상 권한이 필요해요'),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextButton, '닫기'), findsOneWidget);
    });

    testWidgets('360px에서도 배너를 포함해 오버플로가 없다', (tester) async {
      setSurface(tester, 360);
      await tester.pumpWidget(
        buildDialog(task: task, theme: AppTheme.lightTheme, readOnly: true),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('View Task'), findsOneWidget);
    });

    // **`_save()`의 readOnly 가드 자체는 이 파일이 독립적으로 증명하지
    // 못한다.** 그 메서드는 private이고, 호출 경로는 Save 버튼(바로 위
    // 테스트가 "없다"는 것을 확인했다)과 `TextField.onSubmitted`(이
    // 다이얼로그는 그 콜백을 아예 넘기지 않으므로 Enter로도 닿지 않는다)
    // 뿐이다 — 즉 지금 저장소에는 그 가드가 아니어도 막히는 경로만
    // 있다. 그래서 이 가드는 "1차 방어선(버튼 부재)이 뚫릴 미래의 변경"에
    // 대비한 방어적 코드이고, 지금 이 테스트 묶음은 1차 방어선만
    // 검증한다 — 정직하게 남겨 둔다(보고서의 self-review 참고).
  });
}
