// 태스크 창의 모든 칸에 **폰에서 손가락으로 닿는지** 본다.
//
// iOS QA에서 나온 결함이다. 편집 창을 열면 제목·설명·상태까지만 보이고
// 시작일/마감일 행이 아래로 잘렸다. 네 위치(설명 영역, 상태 행, 창 왼쪽
// 여백, 느린 정밀 드래그)로 끌어 봤지만 어느 쪽도 스크롤되지 않았다 —
// 설명 칸을 끌면 iOS '텍스트 스캔' 팝오버가 뜬다. 결과적으로 폰에서는
// 태스크에 기간을 설정할 수 없었다. 달력과 기간 필터가 쓰는 그 값이다.
//
// **스크롤 뷰는 있었다.** 없던 것은 그 안에서 **잡고 끌 비입력 표면**이다.
// `maxHeight: 600` 뷰포트를 `maxLines: 10`으로 높이가 고정된 설명
// `TextField`가 거의 다 먹었고, 남은 제목도 TextField, 상태도
// DropdownButtonFormField라 세로 드래그를 전부 흡수했다. 데스크톱 웹에서
// 같은 잘림이 생겨도 막히지 않은 것은 휠이 있기 때문이다 — 포인터 종류가
// 가른 문제라 화면 크기만 보는 기존 테스트로는 잡히지 않았다.
//
// 그래서 여기서는 "스크롤하면 닿는다"가 아니라 **"스크롤하지 않아도
// 보인다"**를 단정한다. 끌 표면이 없는 한 전자는 폰에서 거짓이다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/ui/core/themes/theme.dart';
import 'package:kanban_board/ui/task/widgets/task_dialog.dart';

import '../../helpers/localized.dart';

/// 세로로 세운 실제 기기들. 320은 이 창의 기존 테스트가 쓰는 하한,
/// 360은 문서화된 지원 최소 폭, 393은 iOS QA를 돌린 기기다.
const _phones = <String, Size>{
  '320x800': Size(320, 800),
  '360x800': Size(360, 800),
  '393x852 (iPhone 17 Pro)': Size(393, 852),
};

void main() {
  final task = Task(
    id: 't1',
    title: 'Existing task',
    status: TaskStatus.inProgress,
    boardId: 'b1',
    startDate: DateTime(2026, 10, 1),
    dueDate: DateTime(2026, 10, 15),
    createdAt: DateTime(2026, 9, 1),
  );

  Future<void> pumpDialog(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      theme: AppTheme.lightTheme,
      home: TaskDialog(
        task: task,
        initialStatus: TaskStatus.backlog,
        boardId: 'b1',
      ),
    ));
    await tester.pump();
  }

  /// 다이얼로그 **카드**가 실제로 차지한 사각형.
  ///
  /// `Dialog` 위젯 자체는 화면을 꽉 채우고 안쪽에 여백을 두므로, 잘림을
  /// 보려면 그려지는 카드(Material)를 재야 한다.
  Rect dialogRect(WidgetTester tester) => tester.getRect(
        find.descendant(of: find.byType(Dialog), matching: find.byType(Material)).first,
      );

  /// 칸들이 그려지는 **내용 영역**.
  ///
  /// 카드가 아니라 이쪽으로 재야 한다. 잘림은 카드 경계가 아니라 이
  /// 뷰포트에서 일어난다 — 카드 안에 있어도 뷰포트 밖이면 보이지 않는다.
  /// 처음에 카드로 쟀다가 393x852에서 결함을 놓쳤다.
  Rect contentRect(WidgetTester tester) =>
      tester.getRect(find.byType(SingleChildScrollView));

  group('폰 세로: 모든 칸이 스크롤 없이 보인다', () {
    for (final entry in _phones.entries) {
      testWidgets(entry.key, (tester) async {
        await pumpDialog(tester, entry.value);

        expect(tester.takeException(), isNull);

        final content = contentRect(tester);
        final dialog = dialogRect(tester);

        // 날짜 두 칸이 결함의 핵심이다. 상태까지는 보였고 그 아래가 잘렸다.
        for (final label in ['Title', 'Description', 'Status', 'Start date', 'Due date']) {
          final finder = find.text(label);
          expect(finder, findsOneWidget, reason: '$label 칸이 트리에 없다');

          // **아래쪽**만 본다. 결함은 칸이 뷰포트 밑으로 밀려나는 것이다.
          // 위쪽까지 재면 `InputDecorator`의 떠 있는 라벨이 테두리 위로
          // 몇 픽셀 올라앉는 것을 잘림으로 오해한다.
          final rect = tester.getRect(finder);
          expect(
            rect.bottom,
            lessThanOrEqualTo(content.bottom + 0.5),
            reason: '"$label"이 내용 영역 아래로 밀려났다. '
                '영역 바닥=${content.bottom} 칸 바닥=${rect.bottom}\n'
                '폰에서는 끌어서 스크롤할 표면이 없으므로 밀려나면 영영 못 쓴다',
          );
        }

        // 저장·취소도 같이 본다. 예전에 한 번 스크롤 밖으로 밀려난 적이 있다.
        for (final label in ['Save', 'Cancel']) {
          final rect = tester.getRect(find.text(label));
          expect(dialog.contains(rect.center), isTrue,
              reason: '"$label" 버튼이 창 밖에 있다');
        }
      });
    }
  });

  testWidgets('비공허성: 창이 화면에 꽉 차 여유가 없는 상태다', (tester) async {
    // 위 단정이 "창이 작아서 다 들어간다"는 이유로 통과하면 뜻이 없다.
    // 폰에서는 창 높이가 화면에 눌려 있어야 한다.
    await pumpDialog(tester, const Size(393, 852));

    final dialog = dialogRect(tester);

    expect(dialog.height, greaterThan(400),
        reason: '창이 이렇게 작으면 잘릴 일이 없다 — 이 테스트가 공허하다');
    expect(dialog.width, lessThan(393),
        reason: '폰 폭에 눌려 있어야 날짜 행이 세로로 쌓이는 분기를 탄다');
  });

  testWidgets('설명 칸이 남는 높이를 쓴다', (tester) async {
    // 설명은 고정 높이가 아니라 **남는 높이**를 받는다. 같은 폭에서 창만
    // 키웠을 때 설명이 같이 커지지 않으면, 어딘가에 높이가 박혀 있다는
    // 뜻이다 — 결함의 원인이었던 `maxLines: 10`이 정확히 그랬다.
    //
    // 상한(600) 아래의 두 높이로 비교한다. 그보다 크면 둘 다 상한에
    // 걸려 같은 값이 나온다.
    Future<double> descriptionHeightAt(double height) async {
      await pumpDialog(tester, Size(900, height));
      return tester.getRect(find.byType(TextField).at(1)).height;
    }

    final short = await descriptionHeightAt(500);
    final tall = await descriptionHeightAt(640);

    expect(tall, greaterThan(short),
        reason: '창을 키웠는데 설명 칸이 그대로다 — 높이가 박혀 있다');
  });
}
