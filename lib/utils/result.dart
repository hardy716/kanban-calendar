/// Flutter 공식 아키텍처 가이드의 Result 유틸리티.
/// 출처: https://github.com/flutter/samples/blob/main/compass_app/app/lib/utils/result.dart
///
/// switch로 평가한다:
/// ```dart
/// switch (result) {
///   case Ok(): print(result.value);
///   case Error(): print(result.error);
/// }
/// ```
library;

sealed class Result<T> {
  const Result();

  /// 성공한 [Result]를 만든다.
  const factory Result.ok(T value) = Ok._;

  /// 실패한 [Result]를 만든다.
  const factory Result.error(Exception error) = Error._;
}

/// 값을 담는 [Result].
final class Ok<T> extends Result<T> {
  const Ok._(this.value);

  final T value;

  @override
  String toString() => 'Result<$T>.ok($value)';
}

/// 오류를 담는 [Result].
///
/// 이름이 `dart:core`의 `Error`를 가린다 — 공식 샘플 그대로다.
/// 이 파일을 import한 곳에서 `dart:core`의 `Error`가 필요하면
/// `import 'dart:core' as core;`로 접근한다.
final class Error<T> extends Result<T> {
  const Error._(this.error);

  final Exception error;

  @override
  String toString() => 'Result<$T>.error($error)';
}
