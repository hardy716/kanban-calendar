import 'package:firebase_core/firebase_core.dart';

import '../../../utils/app_error.dart';

/// Firebase 예외를 [AppError]로 분류한다. **Repository의 catch 블록만**
/// 이 함수를 부른다.
///
/// 전송 예외를 원인으로 바꾸는 일의 제자리는 data/다 — 여기만 SDK의
/// 오류 코드를 안다. 예전에는 이 분류기가 `utils/app_error.dart`에 있어서
/// `utils/`가 firebase_core를 import했고, 그걸 부르는 자리가 UI 열여섯
/// 군데였다. 그 열여섯 군데는 전부 스택트레이스를 `StackTrace.empty`로
/// 넘기고 있었다 — 정작 원본 스택이 살아 있는 곳은 예외를 잡은 catch
/// 블록인데, 거기서 분류하지 않았기 때문이다.
///
/// 이제 UI는 분류를 모른다. Repository가 넘기는 `Result`의 오류는 이미
/// [AppError]이고, UI는 그것을 문구로 바꾸기만 한다.
///
/// `FirebaseAuthException`은 `FirebaseException`의 하위 타입이라 같은
/// 분기를 탄다.
AppError firebaseAppError(Object error, StackTrace stackTrace) {
  if (error is AppError) return error;

  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return const PermissionDenied();
      case 'unauthenticated':
        return const Unauthenticated();
      case 'unavailable':
      case 'deadline-exceeded':
      case 'network-request-failed':
        return const NetworkUnavailable();
      case 'not-found':
        return const NotFound();
      case 'too-many-requests':
        return const TooManyRequests();
    }
  }

  return Unexpected(error, stackTrace);
}
