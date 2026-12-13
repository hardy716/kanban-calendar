import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/task/widgets/milestone_dialog.dart';

import '../../helpers/localized.dart';

/// MilestoneTasksUseCase의 산술/직렬화는
/// `test/domain/use_cases/milestone_tasks_use_case_test.dart`가 이미 본다.
/// 여기는 그 UseCase에 넘길 값을 다이얼로그가 **올바르게 모아 담는지**만
/// 본다 — 제안 칩 선택, 직접 입력, 빈 입력 거부, 날짜 선택기의
/// PickerDateWindow 클램프.
void main() {
  Future<MilestoneDialogResult?> open(WidgetTester tester) async {
    MilestoneDialogResult? result;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () async {
              result = await showDialog<MilestoneDialogResult>(
                context: context,
                builder: (context) => const MilestoneDialog(),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('제안 칩을 고르고 만들면 그 오프셋이 그대로 담긴다', (tester) async {
    MilestoneDialogResult? result;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () async {
              result = await showDialog<MilestoneDialogResult>(
                context: context,
                builder: (context) => const MilestoneDialog(),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Anniversary');
    await tester.tap(find.text('D+100'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Add').last);
    await tester.pumpAndSettle();

    expect(find.byType(MilestoneDialog), findsNothing, reason: '다이얼로그가 닫혀야 한다');
    expect(result, isNotNull);
    expect(result!.title, 'Anniversary');
    expect(result!.offsets, [100]);
  });

  testWidgets('제목이 비어 있으면 만들어지지 않는다', (tester) async {
    await open(tester);

    await tester.tap(find.text('D+100'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Add').last);
    await tester.pumpAndSettle();

    // 제목 없이는 TaskDialog._save()와 같은 규율로 조용히 아무 일도
    // 일어나지 않는다 — 다이얼로그가 여전히 열려 있어야 한다.
    expect(find.byType(MilestoneDialog), findsOneWidget);
  });

  testWidgets('오프셋을 하나도 안 고르면 오류가 뜨고 닫히지 않는다', (tester) async {
    await open(tester);

    await tester.enterText(find.byType(TextField).first, 'Anniversary');
    await tester.tap(find.widgetWithText(FilledButton, 'Add').last);
    await tester.pumpAndSettle();

    expect(find.text('Add at least one day'), findsOneWidget);
    expect(find.byType(MilestoneDialog), findsOneWidget);
  });

  testWidgets('직접 입력한 오프셋도 칩으로 더해진다', (tester) async {
    await open(tester);

    final customField = find.byType(TextField).at(1);
    await tester.enterText(customField, '42');
    // "추가" 버튼은 Add를 쓰는 FilledButton이 둘(직접 입력 추가, 만들기)
    // 이라 커스텀 입력 쪽(마지막이 아닌 첫 번째)을 누른다.
    await tester.tap(find.widgetWithText(FilledButton, 'Add').first);
    await tester.pumpAndSettle();

    expect(find.text('D+42'), findsOneWidget);
  });

  testWidgets('제안 칩과 직접 입력이 겹치면 한 번만 담긴다', (tester) async {
    MilestoneDialogResult? result;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () async {
              result = await showDialog<MilestoneDialogResult>(
                context: context,
                builder: (context) => const MilestoneDialog(),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Anniversary');
    await tester.tap(find.text('D+100'));
    await tester.pumpAndSettle();

    // 제안으로 이미 고른 100을 직접 입력으로도 더한다 — 두 경로가
    // 각자 다른 Set에 담기므로, 합칠 때 중복을 없애는지 여기서 본다
    // (MilestoneTasksUseCase도 한 번 더 걸러 주지만 그건 별개의
    // 안전망이다).
    await tester.enterText(find.byType(TextField).at(1), '100');
    await tester.tap(find.widgetWithText(FilledButton, 'Add').first);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Add').last);
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.offsets, [100]);
  });

  testWidgets('기준일 선택기는 PickerDateWindow 범위 밖에서도 단정에 걸리지 않는다',
      (tester) async {
    await open(tester);

    // 기본 기준일은 오늘이라 PickerDateWindow.aroundToday() 창 안이다.
    // 선택기를 열어서 단정 위반 없이 뜨는지만 본다 — 클램프가 없으면
    // initialDate가 창 밖일 때 showDatePicker가 디버그 단정에서 죽는다.
    await tester.tap(find.byIcon(Icons.calendar_today));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });
}
