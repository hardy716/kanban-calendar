// 태스크 카드의 상대 시각("3일 전")이 **로케일을 따라가는지** 본다.
//
// 이 버그는 실제로 났다. 보드 카드에는 `locale:`을 넘겼는데 태스크 카드에는
// 빼먹어서, 한국어로 전환한 칸반 화면에서 칸 이름과 버튼은 전부 한국어인데
// 카드의 시각만 'a day ago'로 남았다. 브라우저에서 눈으로 보고서야 찾았다.
//
// `timeago`는 ARB가 아니라 자기 테이블에서 문구를 꺼내므로, 번역 누락을
// 보는 `localization_test.dart`가 이것을 잡지 못한다 — 그래서 따로 둔다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/ui/core/localization/timeago_locales.dart';
import 'package:kanban_board/ui/kanban/widgets/task_card.dart';

import '../../helpers/localized.dart';

Task _task() => Task(
      id: 't1',
      title: '책장 정리',
      description: '',
      status: TaskStatus.backlog,
      boardId: 'b1',
      createdAt: DateTime.now().subtract(const Duration(days: 5)),
      updatedAt: DateTime.now().subtract(const Duration(days: 5)),
    );

Future<void> _pump(WidgetTester tester, Locale locale) async {
  await tester.pumpWidget(MaterialApp(
    locale: locale,
    supportedLocales: supportedLocalesForTest,
    localizationsDelegates: appLocalizationsDelegatesForTest,
    home: Scaffold(
      body: TaskCard(task: _task(), onTap: () {}, onDelete: () {}),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(registerTimeagoLocales);

  testWidgets('영어에서는 영문 상대 시각', (tester) async {
    await _pump(tester, const Locale('en'));
    expect(find.text('5 days ago'), findsOneWidget);
  });

  testWidgets('한국어에서는 한국어 상대 시각', (tester) async {
    // 로케일을 넘기지 않으면 여기서 '5 days ago'가 나와 빨개진다.
    await _pump(tester, const Locale('ko'));
    expect(find.text('5일 전'), findsOneWidget);
    expect(find.text('5 days ago'), findsNothing);
  });
}
