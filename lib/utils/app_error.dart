/// 실패의 '원인'만 담는다. 사용자에게 보일 문구는 담지 않는다 —
/// 문구는 UI 레이어(`ui/core/ui/error_feedback.dart`)가 정한다. 원인과 문구를
/// 한 타입에 묶으면 화면마다 다르게 말할 수도, 다국어화할 수도 없다.
///
/// **어디서 만들어지는가**: `data/repositories/`의 catch 블록이
/// `firebaseAppError`로 만든다. 그래서 UI에 닿는 `Result`의 오류는 이미
/// [AppError]다. 전송 예외를 코드로 분류하는 일은 SDK를 아는 레이어의
/// 몫이고, 이 파일은 그 결과 타입만 정의한다 — 그래서 여기에는 Firebase
/// import가 없다.
sealed class AppError implements Exception {
  const AppError();
}

/// 로그인은 돼 있지만 그 일을 할 권한이 없다. Firestore 보안 규칙이 쿼리를
/// 거부한 경우가 여기다.
class PermissionDenied extends AppError {
  const PermissionDenied();
}

/// 유효한 세션이 없다. 토큰이 만료됐거나 다른 곳에서 로그아웃된 경우다.
///
/// `PermissionDenied`와 나누는 이유는 사용자에게 할 말이 다르기 때문이다 —
/// 이쪽은 "다시 로그인하세요", 저쪽은 "권한이 없습니다"다. 합쳐 두면 세션
/// 만료가 권한 문제처럼 보여 사용자가 할 수 있는 일을 못 찾는다.
class Unauthenticated extends AppError {
  const Unauthenticated();
}

/// 로그인은 했지만 이메일을 인증하지 않았다.
///
/// `Unauthenticated`와 나누는 이유는 사용자가 할 일이 다르기 때문이다 —
/// 이쪽은 메일함을 열면 되고, 저쪽은 다시 로그인해야 한다. 합쳐 두면
/// 미인증 사용자가 "세션이 만료됐다"는 엉뚱한 안내를 받는다.
class EmailNotVerified extends AppError {
  const EmailNotVerified();
}

/// 서버에 닿지 못했다. 재시도가 의미 있는 유일한 원인이다 —
/// `data/repositories/retry.dart`가 이 타입만 보고 다시 시도한다.
class NetworkUnavailable extends AppError {
  const NetworkUnavailable();
}

/// 대상 문서가 없다.
class NotFound extends AppError {
  const NotFound();
}

/// 시도가 너무 잦아 잠시 막혔다.
///
/// 일반 문구로 떨어뜨리면 안 된다 — 기다리면 풀린다는 걸 모르는 사용자는
/// 계속 재시도해서 잠금만 길어진다. 사용자가 할 수 있는 일이 있는 원인이다.
class TooManyRequests extends AppError {
  const TooManyRequests();
}

/// 원인을 특정하지 못한 실패.
///
/// 원본 예외와 스택을 **반드시** 들고 간다. 사용자에게는 일반 문구를 보여주더라도
/// 로그에는 원본이 남아야 한다. 이걸 버리면 지금의 `catch { return false }`를
/// 포장만 바꿔 되살리는 셈이고, 이번에 겪은 permission-denied 버그가 정확히
/// 그렇게 숨었다.
class Unexpected extends AppError {
  final Object error;
  final StackTrace stackTrace;

  const Unexpected(this.error, this.stackTrace);
}

/// 이미 분류된 원인이면 그대로, 아니면 [Unexpected]로 감싼다.
///
/// UI가 쓰는 마지막 그물이다 — `Result`의 오류 채널 타입이 `Exception`이라
/// 타입만으로는 "분류된 것"을 강제할 수 없으므로, 문구로 바꾸기 직전에 한
/// 번 통과시킨다. 정상 경로에서는 아무 일도 하지 않는다(이미 [AppError]다).
///
/// 여기서 Firebase 코드를 보지 **않는다**. 그 일은 스택이 살아 있는
/// Repository의 catch 블록이 `firebaseAppError`로 한다.
AppError toAppError(Object error, StackTrace stackTrace) =>
    error is AppError ? error : Unexpected(error, stackTrace);
