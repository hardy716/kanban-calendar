// Firebase 오류 코드를 [AppError]로 옮기는 표. 사용자가 보는 문구가 여기서
// 갈린다 — 분류를 틀리면 권한 문제가 네트워크 장애로, 세션 만료가 "알 수
// 없는 오류"로 보인다.
//
// 이 표는 `utils/app_error.dart`에 있다가 data/로 내려왔다. 전송 예외를
// 원인으로 바꾸는 일은 SDK를 아는 레이어의 몫이고, 그래야 스택이 살아
// 있는 catch 블록에서 분류할 수 있다.

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/shared/firebase_app_error.dart';
import 'package:kanban_board/utils/app_error.dart';

FirebaseException _store(String code) =>
    FirebaseException(plugin: 'cloud_firestore', code: code);

void main() {
  final stack = StackTrace.current;

  test('permission-denied는 PermissionDenied로', () {
    expect(firebaseAppError(_store('permission-denied'), stack),
        isA<PermissionDenied>());
  });

  test('unauthenticated는 Unauthenticated로', () {
    // PermissionDenied와 나뉘어야 한다 — 사용자에게 할 말이 다르다.
    expect(firebaseAppError(_store('unauthenticated'), stack),
        isA<Unauthenticated>());
  });

  test('unavailable은 NetworkUnavailable로', () {
    expect(firebaseAppError(_store('unavailable'), stack),
        isA<NetworkUnavailable>());
  });

  test('deadline-exceeded도 NetworkUnavailable로', () {
    expect(firebaseAppError(_store('deadline-exceeded'), stack),
        isA<NetworkUnavailable>());
  });

  test('network-request-failed(Auth)도 NetworkUnavailable로', () {
    // FirebaseAuthException은 FirebaseException의 하위 타입이라 같은
    // 분기를 탄다. 그 사실이 깨지면 로그인 중 네트워크 장애가 Unexpected가
    // 된다.
    expect(
      firebaseAppError(FirebaseAuthException(code: 'network-request-failed'),
          stack),
      isA<NetworkUnavailable>(),
    );
  });

  test('not-found는 NotFound로', () {
    expect(firebaseAppError(_store('not-found'), stack), isA<NotFound>());
  });

  test('too-many-requests는 TooManyRequests로', () {
    // 일반 문구로 떨어지면 사용자가 계속 재시도해서 잠금만 길어진다.
    expect(firebaseAppError(FirebaseAuthException(code: 'too-many-requests'),
        stack), isA<TooManyRequests>());
  });

  test('모르는 Firebase 코드는 Unexpected로', () {
    expect(firebaseAppError(_store('aborted'), stack), isA<Unexpected>());
  });

  test('Firebase가 아닌 예외도 Unexpected로', () {
    expect(firebaseAppError(FormatException('bad'), stack), isA<Unexpected>());
  });

  test('Unexpected는 원본 예외와 스택을 버리지 않는다', () {
    // 이걸 버리면 catch { return false }를 포장만 바꿔 되살리는 셈이다.
    final original = FormatException('bad');
    final result = firebaseAppError(original, stack) as Unexpected;

    expect(result.error, same(original));
    expect(result.stackTrace, same(stack));
  });

  test('이미 AppError면 그대로 통과시킨다', () {
    const already = PermissionDenied();
    expect(firebaseAppError(already, stack), same(already));
  });
}
