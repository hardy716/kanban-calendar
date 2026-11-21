// 태스크 창의 날짜 칸이 **실제 폰트로** 한 줄에 들어가는지 본다.
//
// 이 파일이 따로 있는 이유가 측정 도구다. 위젯 테스트의 기본 폰트는 글리프
// 하나가 fontSize 정사각형이라 폭이 글자 수에 비례한다 — 그 자로 재면 옛
// 표기 `2026-10-15`조차 320px에서 넘친다고 나오고, 반대로 짧은 한글이
// 넉넉하다고 나온다. 둘 다 거짓이다. 여기서는 `FontLoader`로 Pretendard를
// 올려 진짜 글자 폭으로 잰다.
//
// 재는 대상: 날짜 칸은 좁은 폭에서 Column 분기를 타 다이얼로그 전체 폭을
// 쓰는데, 그 안에서 글자에 남는 자리는 320px에서 124px·360px에서
// 164px뿐이다(나머지는 패딩과 48px 지우기 버튼이 가져간다).
//
// 실측(Pretendard 16):
//   옛 `2026-10-15`                90.1
//   `yMd`  ko `2026. 10. 15.`      96.6   en `10/15/2026`     86.9
//   `yMMMd` ko `2026년 10월 15일`  127.3   en `Oct 15, 2026`   97.9
//
// `yMMMd`가 320px 한국어에서만 3px 넘친다. `numericDateLabel`이 철자
// 형태가 아니라 숫자 형태인 이유가 이것이다. 포맷을 바꾸려는 사람은 이
// 테스트를 먼저 보면 된다.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/task/task.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';
import 'package:kanban_board/ui/core/themes/theme.dart';
import 'package:kanban_board/ui/task/widgets/task_dialog.dart';

import '../../helpers/localized.dart';

/// 번들된 Pretendard를 테스트 바인딩에 올린다. 올리지 않으면 아래 단정은
/// 글자 수를 재는 것이 되어 아무것도 보장하지 못한다.
Future<void> _loadPretendard() async {
  final loader = FontLoader('Pretendard');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    final bytes = File('assets/fonts/Pretendard-$weight.otf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

void main() {
  setUpAll(_loadPretendard);

  final task = Task(
    id: 't1',
    title: 'Existing task',
    status: TaskStatus.inProgress,
    boardId: 'b1',
    startDate: DateTime(2026, 10, 1),
    dueDate: DateTime(2026, 10, 15),
    createdAt: DateTime(2026, 9, 1),
  );

  /// [width]에서 [locale]로 편집 창을 세운다.
  Future<void> pumpDialog(
    WidgetTester tester, {
    required double width,
    required String locale,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: Locale(locale),
      theme: AppTheme.lightTheme,
      home: TaskDialog(
        task: task,
        initialStatus: TaskStatus.backlog,
        boardId: 'b1',
      ),
    ));
    await tester.pump();
  }

  /// [text]가 한 줄인지. 폭 제한이 없을 때의 높이가 곧 한 줄 높이다.
  void expectSingleLine(WidgetTester tester, String text) {
    final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
    final oneLine = paragraph.getMaxIntrinsicHeight(double.infinity);

    expect(
      paragraph.size.height,
      lessThanOrEqualTo(oneLine + 0.5),
      reason: '"$text"가 줄을 바꿨다 — 칸 높이가 두 배가 되고, 가뜩이나 '
          '아래가 잘리는 창에서 날짜 행이 더 밀려난다',
    );
  }

  // 320은 이 창의 기존 테스트가 쓰는 하한, 360은 문서화된 지원 최소 폭이다.
  for (final width in [320.0, 360.0]) {
    testWidgets('$width px 영어: 날짜가 한 줄에 들어간다', (tester) async {
      await pumpDialog(tester, width: width, locale: 'en');

      expect(tester.takeException(), isNull);
      expectSingleLine(tester, '10/1/2026');
      expectSingleLine(tester, '10/15/2026');
    });

    testWidgets('$width px 한국어: 날짜가 한 줄에 들어간다', (tester) async {
      await pumpDialog(tester, width: width, locale: 'ko');

      expect(tester.takeException(), isNull);
      expectSingleLine(tester, '2026. 10. 1.');
      expectSingleLine(tester, '2026. 10. 15.');
    });
  }

  testWidgets('비공허성: 폰트가 실제로 올라갔다', (tester) async {
    // Pretendard가 올라가지 않으면 기본 테스트 폰트가 쓰이고, 거기서는
    // 글리프가 fontSize 정사각형이라 폭이 글자 수 × fontSize가 된다.
    // 그 상태로는 위 단정들이 실제 레이아웃과 무관해진다.
    await pumpDialog(tester, width: 360, locale: 'ko');

    final paragraph =
        tester.renderObject<RenderParagraph>(find.text('2026. 10. 15.'));
    final style = paragraph.text.style!;
    final painter = TextPainter(
      text: TextSpan(text: '2026. 10. 15.', style: style),
      textDirection: TextDirection.ltr,
    )..layout();

    final squareGlyphWidth = '2026. 10. 15.'.length * style.fontSize!;

    expect(
      painter.width,
      lessThan(squareGlyphWidth * 0.9),
      reason: '글자 폭이 글자 수에 비례한다 — Pretendard가 올라가지 않았고 '
          '기본 테스트 폰트로 재고 있다',
    );
  });
}
