import 'package:flutter/material.dart';

import '../../../utils/app_error.dart';

/// 원인별 사용자 문구. 특정된 원인은 구체적으로, 미상은 일반 문구로.
///
/// 앱의 다른 UI 문구가 모두 영어라 여기도 영어로 맞춘다.
String errorMessage(AppError error) => switch (error) {
      PermissionDenied() => 'You do not have permission to do that.',
      Unauthenticated() => 'Your session has expired. Please sign in again.',
      EmailNotVerified() =>
        'Please verify your email first. Check your inbox.',
      NetworkUnavailable() => 'Cannot reach the network. Check your connection.',
      NotFound() => 'That item no longer exists.',
      TooManyRequests() =>
        'Too many attempts. Please wait a moment and try again.',
      Unexpected() => 'Something went wrong.',
    };

/// `Result`의 오류를 문구로 바꾼다. 화면이 직접 쓰는 입구다.
///
/// `Exception`을 받는 이유는 `Result.error`의 채널 타입이 그것이기 때문이다.
/// 분류는 이미 Repository가 끝냈고 여기 오는 값은 [AppError]지만, 타입이
/// 그것을 강제하지는 못하므로 [toAppError]를 한 번 통과시킨다.
///
/// 예전에는 이 변환을 **화면마다** 했다 — `errorMessage(toAppError(e,
/// StackTrace.empty))`가 열여섯 군데 흩어져 있었고, 전부 스택을 버리고
/// 있었다. 지금은 화면이 분류를 모른다.
String errorMessageOf(Exception error) =>
    errorMessage(toAppError(error, StackTrace.current));

/// 실패를 사용자에게 알린다.
///
/// 여기서는 로그를 남기지 않는다. 원본 예외와 연산 이름은 Repository의 catch
/// 블록이 이미 남겼다 — 여기서 또 남기면 같은 실패가 두 번 찍히고, 연산
/// 이름이라는 더 쓸모 있는 맥락도 없다.
void showAppError(BuildContext context, Exception error) =>
    showAppErrorOn(ScaffoldMessenger.of(context), error);

/// `BuildContext`가 await를 건너 살아남지 못하는 자리에서 쓴다.
///
/// 다이얼로그를 먼저 닫고 비동기 작업을 하는 경우가 그렇다 — 작업이 끝났을 때
/// 그 context는 이미 죽어 있다. `ScaffoldMessengerState`는 State 객체라
/// await를 건너 살아남으므로, 닫기 전에 잡아 두면 mounted 검사가 필요 없다.
void showAppErrorOn(ScaffoldMessengerState messenger, Exception error) {
  messenger.showSnackBar(
    SnackBar(content: Text(errorMessageOf(error))),
  );
}
