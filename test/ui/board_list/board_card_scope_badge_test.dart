// 전체(All) 스코프에서 보드 카드가 소속을 보여준다.
//
// 전체는 개인 보드와 여러 그룹의 보드를 한 목록에 섞는다. 배지가 없으면
// 이름이 같은 보드 둘("회의", "회의")을 구별할 방법이 아예 없다. 반대로
// My나 그룹 하나를 보고 있을 때는 목록 전체가 같은 소속이라 배지가 같은
// 말을 반복하는 소음이 된다 — 그래서 전체일 때만 단다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/ui/board_list/widgets/board_card.dart';

import '../../helpers/localized.dart';

Board _board({String? groupId}) => Board(
      id: 'b1',
      name: '회의',
      ownerId: groupId == null ? 'u1' : 'group:$groupId',
      groupId: groupId,
      createdAt: DateTime(2026, 10, 1),
    );

Future<void> _pump(WidgetTester tester, {String? scopeLabel}) =>
    tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      home: Scaffold(
        body: SizedBox(
          width: 320,
          height: 200,
          child: BoardCard(
            board: _board(groupId: scopeLabel == null ? null : 'g1'),
            iconColor: Colors.blue,
            onTap: () {},
            onEdit: null,
            onDelete: null,
            scopeLabel: scopeLabel,
          ),
        ),
      ),
    ));

void main() {
  testWidgets('scopeLabel을 주면 카드에 그 소속이 보인다', (tester) async {
    await _pump(tester, scopeLabel: '우리 팀');
    await tester.pumpAndSettle();

    expect(find.text('우리 팀'), findsOneWidget);
    // 보드 이름은 그대로 있다 — 배지가 제목을 밀어내지 않는다.
    expect(find.text('회의'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scopeLabel이 없으면 아무것도 그리지 않는다', (tester) async {
    await _pump(tester);
    await tester.pumpAndSettle();

    expect(find.text('회의'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // 배지 자리가 비어 있어도 레이아웃이 깨지지 않는다 — Spacer가
    // 남은 높이를 먹으므로 "생성" 줄은 여전히 바닥에 붙는다.
    final texts = tester.widgetList<Text>(find.byType(Text)).length;
    expect(texts, 2, reason: '제목과 "생성" 줄 둘뿐이어야 한다');
  });

  testWidgets('아주 긴 그룹 이름도 오버플로를 내지 않는다', (tester) async {
    await _pump(tester, scopeLabel: '아주 아주 아주 아주 아주 아주 긴 그룹 이름입니다 정말로');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final badge = tester.widget<Text>(
      find.text('아주 아주 아주 아주 아주 아주 긴 그룹 이름입니다 정말로'),
    );
    expect(badge.overflow, TextOverflow.ellipsis);
    expect(badge.maxLines, 1);
  });
}
