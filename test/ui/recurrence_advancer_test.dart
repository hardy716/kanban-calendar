import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/ui/recurrence_advancer.dart';

void main() {
  testWidgets('첫 빌드에서 한 번 돌린다', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
      home: RecurrenceAdvancer(
        onAdvance: () async => calls++,
        child: const SizedBox(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(calls, 1);
  });

  testWidgets('리빌드만으로는 다시 돌지 않는다', (tester) async {
    var calls = 0;
    Widget build() => MaterialApp(
          home: RecurrenceAdvancer(
            onAdvance: () async => calls++,
            child: const SizedBox(),
          ),
        );

    await tester.pumpWidget(build());
    await tester.pumpAndSettle();
    await tester.pumpWidget(build());
    await tester.pumpAndSettle();

    expect(calls, 1, reason: '화면이 다시 그려질 때마다 쓰기를 날리면 안 된다');
  });

  testWidgets('포그라운드로 돌아오면 다시 돌린다', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
      home: RecurrenceAdvancer(
        onAdvance: () async => calls++,
        child: const SizedBox(),
      ),
    ));
    await tester.pumpAndSettle();

    // `handleAppLifecycleStateChanged`는 `@protected`이지만 Flutter 자체
    // 테스트(`packages/flutter/test/widgets/binding_test.dart`)도 위젯 테스트
    // 안에서 `tester.binding`을 통해 똑같이 부른다 — 생명주기 전환을
    // 일으키는 공식적인 방법이다. 같은 상태를 두 번 주면 내부에서
    // `lifecycleState == state`로 걸러지므로, paused를 먼저 줘 상태를
    // 바꾼 뒤 resumed로 돌아와야 두 번째 호출이 실제로 일어난다.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(calls, 2);
  });

  testWidgets(
      '리빌드가 아니라 observer가 resumed를 만든다는 것을 증명한다',
      (tester) async {
    // 위 "다시 돌린다" 테스트가 통과하는 것만으로는, 그 두 번째 호출이
    // `didChangeAppLifecycleState`에서 왔는지 아니면 `pumpAndSettle`이
    // 일으킨 우연한 리빌드에서 왔는지 구분되지 않는다. 그래서 여기서는
    // 생명주기를 전혀 건드리지 않고 pump만 여러 번 반복해, 그것만으로는
    // 몇 번을 더 그려도 두 번째 호출이 생기지 않음을 보인다 — "리빌드만으로는
    // 다시 돌지 않는다" 테스트와 같은 주장이지만, pump 횟수를 더 늘려
    // 우연이 아님을 다진다.
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
      home: RecurrenceAdvancer(
        onAdvance: () async => calls++,
        child: const SizedBox(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(calls, 1);

    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(calls, 1, reason: 'pump를 반복해도 observer 없이는 다시 돌지 않는다');
  });
}
