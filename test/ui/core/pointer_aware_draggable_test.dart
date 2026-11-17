// 드래그 시작 조건이 **입력 장치마다 다르다**는 계약을 고정한다.
//
// 이 파일이 생긴 이유: macOS 앱을 실제로 조작해 보니 카드를 끌어도 아무
// 일도 일어나지 않았다. 0.3초를 눌러야 했는데 그 사실은 화면 어디에도
// 없었다. 모바일 제스처(LongPressDraggable)를 데스크톱에 그대로 쓰고
// 있었던 것이다.
//
// 반대 방향도 같이 막는다 — 터치에서 즉시 드래그로 바꿔버리면 칸반 컬럼의
// 세로 스크롤을 빼앗는다. 그래서 두 경로를 **둘 다** 단정한다.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/ui/pointer_aware_draggable.dart';

import '../../helpers/localized.dart';

const _delay = Duration(milliseconds: 300);

/// 드래그 가능한 카드 하나와, 그것을 받는 영역 하나.
class _Harness extends StatelessWidget {
  const _Harness({required this.started, required this.dropped, this.onTap});

  final List<String> started;
  final List<String> dropped;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      localizationsDelegates: appLocalizationsDelegatesForTest,
      supportedLocales: supportedLocalesForTest,
      locale: testLocale,
      home: Scaffold(
        body: Column(
          children: [
            PointerAwareDraggable<String>(
              data: 'card',
              delay: _delay,
              onDragStarted: () => started.add('card'),
              feedback: const SizedBox(width: 100, height: 40),
              childWhenDragging: const SizedBox(
                key: Key('dragging'),
                width: 100,
                height: 40,
              ),
              child: GestureDetector(
                onTap: onTap,
                child: Container(
                  key: const Key('card'),
                  width: 100,
                  height: 40,
                  color: const Color(0xFF00FF00),
                ),
              ),
            ),
            DragTarget<String>(
              onAcceptWithDetails: (details) => dropped.add(details.data),
              builder: (context, _, __) => Container(
                key: const Key('target'),
                width: 200,
                height: 200,
                color: const Color(0xFF0000FF),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  late List<String> started;
  late List<String> dropped;

  setUp(() {
    started = [];
    dropped = [];
  });

  Future<void> pump(WidgetTester tester, {VoidCallback? onTap}) =>
      tester.pumpWidget(
        _Harness(started: started, dropped: dropped, onTap: onTap),
      );

  group('마우스', () {
    testWidgets('끌면 **기다리지 않고** 바로 시작한다', (tester) async {
      await pump(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('card'))),
        kind: PointerDeviceKind.mouse,
      );
      // 누르고 바로 움직인다. 시간은 한 틱도 흐르지 않는다.
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();

      expect(started, ['card'], reason: '마우스는 즉시 끌려야 한다');
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('끌어서 놓으면 대상이 데이터를 받는다', (tester) async {
      await pump(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('card'))),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(const Offset(0, 10));
      await tester.pump();
      await gesture.moveTo(tester.getCenter(find.byKey(const Key('target'))));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(dropped, ['card']);
    });

    testWidgets('움직이지 않고 떼면 드래그가 아니라 탭이다', (tester) async {
      // 즉시 드래그가 탭을 집어삼키면 카드를 열 수 없게 된다.
      var taps = 0;
      await pump(tester, onTap: () => taps++);

      await tester.tap(find.byKey(const Key('card')),
          kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();

      expect(taps, 1);
      expect(started, isEmpty);
    });
  });

  group('터치', () {
    testWidgets('바로 끌면 시작하지 않는다 — 스크롤을 빼앗지 않는다',
        (tester) async {
      await pump(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('card'))),
      );
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();

      expect(started, isEmpty, reason: '터치가 즉시 끌리면 세로 스크롤이 죽는다');

      // 지연 시간이 지나도 마찬가지다 — 이미 움직여서 취소됐다.
      await tester.pump(_delay * 2);
      expect(started, isEmpty);

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('누르고 기다린 뒤 끌면 시작한다', (tester) async {
      await pump(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('card'))),
      );
      await tester.pump(_delay + const Duration(milliseconds: 50));
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();

      expect(started, ['card']);

      await gesture.moveTo(tester.getCenter(find.byKey(const Key('target'))));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(dropped, ['card']);
    });
  });

  testWidgets('드래그 중에는 childWhenDragging을 그린다', (tester) async {
    await pump(tester);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('card'))),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();

    expect(find.byKey(const Key('dragging')), findsOneWidget);

    await gesture.up();
    await tester.pumpAndSettle();
  });
}
