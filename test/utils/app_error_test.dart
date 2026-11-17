// [toAppError]는 UI가 쓰는 마지막 그물이다. Firebase 코드를 보지 않는다 —
// 그 표는 data/repositories/shared/firebase_app_error.dart에 있고 거기 테스트가
// 따로 있다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/utils/app_error.dart';

void main() {
  final stack = StackTrace.current;

  test('이미 AppError면 그대로 통과시킨다 — 정상 경로다', () {
    // Repository가 분류를 끝내고 넘기므로, UI에 닿는 값은 거의 항상
    // 여기로 들어온다.
    const already = PermissionDenied();
    expect(toAppError(already, stack), same(already));
  });

  test('분류되지 않은 예외는 Unexpected로 감싼다', () {
    expect(toAppError(FormatException('bad'), stack), isA<Unexpected>());
  });

  test('Unexpected는 원본 예외와 스택을 버리지 않는다', () {
    final original = FormatException('bad');
    final result = toAppError(original, stack) as Unexpected;

    expect(result.error, same(original));
    expect(result.stackTrace, same(stack));
  });

  test('utils는 Firebase를 모른다 — 코드를 보고 분류하지 않는다', () {
    // 이 단정이 깨졌다면 분류 표가 utils로 되돌아온 것이다. 그러면
    // utils/가 다시 firebase_core를 import하게 되고, 스택이 없는 UI에서
    // 분류하던 옛 구조로 되돌아간다.
    //
    // FirebaseException을 쓰지 않고 `code`를 가진 **아무 예외**로 본다 —
    // 이 파일이 Firebase를 import하지 않아야 단정에 설득력이 있다.
    expect(toAppError(_HasCode('permission-denied'), stack), isA<Unexpected>());
  });
}

/// Firebase 예외와 같은 모양(`code`)이지만 Firebase 타입이 아닌 예외.
class _HasCode implements Exception {
  const _HasCode(this.code);
  final String code;
}
