import 'package:flutter/material.dart';

/// 반복 회차 전진 패스를 **앱 시작과 포그라운드 복귀 시 한 번씩** 돌린다.
///
/// 위젯인 이유는 생명주기 때문이다. 전진은 "날짜가 지났는가"에 의존하므로
/// 앱이 열릴 때와 자정을 넘겨 돌아올 때 확인해야 하는데, 그 신호를 받는
/// 자리는 `WidgetsBindingObserver`뿐이다.
///
/// 화면이 아니라 래퍼다 — 아무것도 그리지 않고 [child]를 그대로 통과시킨다.
/// ViewModel에 두지 않은 이유: 전진은 화면 하나의 관심사가 아니라 앱 전체에
/// 한 번 일어나야 하는 일이고, ViewModel에 두면 그 화면에 들어갈 때마다
/// 돌거나 그 화면에 안 들어가면 영영 안 돈다.
///
/// 실패를 사용자에게 알리지 않는다. 배경 작업이고, 못 돌면 다음 실행에서
/// 같은 일을 다시 시도하면 된다 — 전진은 멱등이다.
class RecurrenceAdvancer extends StatefulWidget {
  final Future<void> Function() onAdvance;
  final Widget child;

  const RecurrenceAdvancer({
    super.key,
    required this.onAdvance,
    required this.child,
  });

  @override
  State<RecurrenceAdvancer> createState() => _RecurrenceAdvancerState();
}

class _RecurrenceAdvancerState extends State<RecurrenceAdvancer>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // initState에서 직접 await하지 않는다 — 첫 프레임을 막지 않기 위해서다.
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onAdvance());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // resumed만 본다. paused·inactive에서 쓰기를 날리면 앱이 내려가는
    // 중에 미완료 쓰기가 남는다.
    if (state == AppLifecycleState.resumed) {
      widget.onAdvance();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
