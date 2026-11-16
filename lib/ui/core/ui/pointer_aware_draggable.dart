import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 드래그를 **입력 장치에 따라** 다르게 시작하는 Draggable.
///
///   - 마우스: 끌면 바로 시작한다.
///   - 그 밖(터치·스타일러스·알 수 없음): [delay]만큼 누르고 있어야 시작한다.
///
/// 왜 나누는가. 터치에서 즉시 드래그를 걸면 **세로 스크롤을 빼앗는다** —
/// 칸반 컬럼은 스크롤되는 목록이라, 카드를 쓸어 올리려던 손가락이 매번
/// 카드를 집어 든다. 그래서 모바일은 길게 눌러야 한다.
///
/// 마우스에는 그 문제가 없다. 스크롤에 휠이라는 별도의 입력이 있어서
/// 드래그를 가로채도 잃는 것이 없다. 그런데도 롱프레스를 그대로 쓰면
/// 데스크톱 사용자는 **카드를 끌어도 아무 일도 일어나지 않는** 앱을 만난다 —
/// 0.3초를 눌러야 한다는 것은 화면 어디에도 쓰여 있지 않다. macOS 앱을
/// 실제로 조작해 보고 발견한 것이 이것이다.
///
/// 트랙패드는 따로 다루지 않는다. 클릭-드래그는
/// [PointerDeviceKind.mouse]로 들어오고([PointerDeviceKind.trackpad]는
/// 두 손가락 팬/줌 제스처 쪽이다), 그쪽은 포인터 다운이 아니라
/// `PointerPanZoom` 이벤트라 어느 recognizer도 받지 않는다.
///
/// 스타일러스는 터치 쪽에 둔다. 스타일러스를 쓰는 화면은 보통 터치
/// 스크린이고, 거기서 즉시 드래그는 터치와 똑같이 스크롤을 빼앗는다.
///
/// ## 구현
///
/// recognizer는 [Draggable]이 `initState`에서 **한 번** 만든다 — 포인터가
/// 도착한 뒤에 고를 수 없다. 그래서 장치 집합이 서로 겹치지 않는 두
/// Draggable을 겹쳐 둔다. `supportedDevices`가 `isPointerAllowed`에서
/// 거르므로 한 포인터에 대해 많아야 하나만 제스처 아레나에 들어간다.
class PointerAwareDraggable<T extends Object> extends StatelessWidget {
  const PointerAwareDraggable({
    super.key,
    required this.data,
    required this.feedback,
    required this.child,
    this.childWhenDragging,
    this.delay = const Duration(milliseconds: 300),
    this.onDragStarted,
    this.onDragUpdate,
    this.onDragEnd,
    this.onDraggableCanceled,
  });

  final T data;
  final Widget feedback;
  final Widget child;
  final Widget? childWhenDragging;

  /// 터치에서 드래그가 시작되기까지 눌러야 하는 시간. 마우스에는 쓰이지 않는다.
  final Duration delay;

  final VoidCallback? onDragStarted;
  final DragUpdateCallback? onDragUpdate;
  final DragEndCallback? onDragEnd;
  final DraggableCanceledCallback? onDraggableCanceled;

  @override
  Widget build(BuildContext context) {
    return _MouseDraggable<T>(
      data: data,
      feedback: feedback,
      childWhenDragging: childWhenDragging ?? const SizedBox.shrink(),
      onDragStarted: onDragStarted,
      onDragUpdate: onDragUpdate,
      onDragEnd: onDragEnd,
      onDraggableCanceled: onDraggableCanceled,
      child: _TouchDraggable<T>(
        data: data,
        delay: delay,
        feedback: feedback,
        childWhenDragging: childWhenDragging ?? const SizedBox.shrink(),
        onDragStarted: onDragStarted,
        onDragUpdate: onDragUpdate,
        onDragEnd: onDragEnd,
        onDraggableCanceled: onDraggableCanceled,
        child: child,
      ),
    );
  }
}

/// 마우스로 끌면 즉시 시작한다. 마우스 외의 포인터는 쳐다보지 않는다.
class _MouseDraggable<T extends Object> extends Draggable<T> {
  const _MouseDraggable({
    required super.data,
    required super.feedback,
    required super.child,
    super.childWhenDragging,
    super.onDragStarted,
    super.onDragUpdate,
    super.onDragEnd,
    super.onDraggableCanceled,
  });

  @override
  MultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) {
    return ImmediateMultiDragGestureRecognizer(
      supportedDevices: const {PointerDeviceKind.mouse},
      allowedButtonsFilter: allowedButtonsFilter,
    )..onStart = onStart;
  }
}

/// 마우스가 아닌 포인터에서만 동작한다. [LongPressDraggable]과 같되 장치를
/// 좁힌 것뿐이다.
///
/// `unknown`을 여기 두는 이유는 안전한 쪽이기 때문이다 — 무엇인지 모르는
/// 포인터에 즉시 드래그를 걸어 스크롤을 빼앗는 것보다, 길게 눌러야 하는
/// 쪽이 덜 나쁘다. 위젯 테스트의 기본 포인터도 touch다.
class _TouchDraggable<T extends Object> extends LongPressDraggable<T> {
  const _TouchDraggable({
    required super.data,
    required super.feedback,
    required super.child,
    required super.delay,
    super.childWhenDragging,
    super.onDragStarted,
    super.onDragUpdate,
    super.onDragEnd,
    super.onDraggableCanceled,
  });

  @override
  DelayedMultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) {
    return DelayedMultiDragGestureRecognizer(
      delay: delay,
      supportedDevices: const {
        PointerDeviceKind.touch,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
        PointerDeviceKind.unknown,
      },
    )..onStart = (Offset position) {
        final Drag? result = onStart(position);
        if (result != null && hapticFeedbackOnStart) {
          HapticFeedback.selectionClick();
        }
        return result;
      };
  }
}
