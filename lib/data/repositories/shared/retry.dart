import 'package:logging/logging.dart';

import '../../../utils/app_error.dart';
import '../../../utils/result.dart';

final _log = Logger('withRetry');

/// 기본 재시도 횟수. 최초 시도를 뺀 숫자다 — 전부 실패하면 네 번 호출된다.
const int kRetryAttempts = 3;

/// 첫 대기 시간. 시도마다 두 배가 된다 — 200ms, 400ms, 800ms.
const Duration kRetryBaseDelay = Duration(milliseconds: 200);

/// 테스트가 시계를 대신 돌릴 수 있게 열어 둔 구멍.
typedef Sleep = Future<void> Function(Duration duration);

Future<void> _wait(Duration duration) => Future<void>.delayed(duration);

/// 일시적 실패를 지수 백오프로 다시 시도한다.
///
/// Riverpod을 걷어내며 사라진 기능을 Repository 안에 되살린 것이다. 옛
/// `appRetryPolicy`는 provider 레이어에 달려 있어서 `ProviderScope`와 함께
/// 통째로 없어졌고, provider 패키지에는 대응물이 없다. 그동안 사용자는
/// 지하철에서 신호가 한 번 끊기면 바로 오류 화면을 봤다.
///
/// 되살리면서 자리를 옮긴 것은 손해가 아니라 이득이다. 여기서는 실패의
/// **원인**을 알 수 있다 — 옛 정책은 Firestore 코드 문자열
/// (`unavailable`/`deadline-exceeded`)을 직접 봤지만, 지금은 Repository가
/// 이미 [AppError]로 분류해 놓았으므로 [NetworkUnavailable] 하나만 보면
/// 된다.
///
/// **[NetworkUnavailable]만 다시 시도한다.** 나머지는 기다린다고 달라지지
/// 않는다:
///   - [PermissionDenied]·[Unauthenticated]: 영구적이다. 다시 시도하면
///     사용자만 800ms 더 기다린다.
///   - [NotFound]: 없는 문서는 계속 없다.
///   - [TooManyRequests]: 다시 시도하는 것이 **해롭다** — 잠금이 길어진다.
///   - [Unexpected]: 무슨 일인지 모르는데 되풀이할 이유가 없다. 쓰기였다면
///     중복을 만들 수도 있다.
///
/// 멱등이 아닌 연산에는 걸지 않는다. 호출부의 책임이다 — `add`는 시도마다
/// 새 문서 id를 발급하므로 재시도가 중복 태스크를 만든다.
Future<Result<T>> withRetry<T>(
  Future<Result<T>> Function() action, {
  int attempts = kRetryAttempts,
  Duration baseDelay = kRetryBaseDelay,
  Sleep sleep = _wait,
}) async {
  var delay = baseDelay;

  for (var remaining = attempts;; remaining--) {
    final result = await action();

    if (result is! Error<T>) return result;
    if (result.error is! NetworkUnavailable) return result;
    if (remaining <= 0) {
      _log.warning('재시도를 $attempts회 모두 쓰고도 네트워크에 닿지 못했다');
      return result;
    }

    await sleep(delay);
    delay *= 2;
  }
}
