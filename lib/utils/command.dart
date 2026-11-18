/// Flutter 공식 아키텍처 가이드의 Command 유틸리티.
/// 출처: https://github.com/flutter/samples/blob/main/compass_app/app/lib/utils/command.dart
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'result.dart';

typedef CommandAction0<T> = Future<Result<T>> Function();
typedef CommandAction1<T, A> = Future<Result<T>> Function(A);

/// ViewModel과의 상호작용을 돕는다.
///
/// 동작 하나를 감싸 실행 중·오류 상태를 드러내고,
/// 끝나기 전에는 다시 실행되지 않도록 막는다.
///
/// 인자 없는 동작은 [Command0], 인자 하나짜리는 [Command1].
/// 동작은 반드시 [Result]를 반환한다.
abstract class Command<T> extends ChangeNotifier {
  Command();

  bool _running = false;

  /// 실행 **도중에** 폐기됐는지. [_execute]의 마지막 알림만 이 값을 본다 —
  /// 자세한 이유는 거기 적혀 있다.
  bool _disposed = false;

  /// 동작이 실행 중이면 true.
  bool get running => _running;

  Result<T>? _result;

  /// 오류로 끝났으면 true.
  bool get error => _result is Error;

  /// 성공으로 끝났으면 true.
  bool get completed => _result is Ok;

  /// 마지막 실행 결과.
  Result<T>? get result => _result;

  /// 마지막 결과를 비운다.
  void clearResult() {
    _result = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> _execute(CommandAction0<T> action) async {
    // 같은 동작이 겹쳐 실행되는 것을 막는다 — 버튼 연타가 대표적이다.
    if (_running) return;

    _running = true;
    _result = null;
    notifyListeners();

    try {
      _result = await action();
    } finally {
      _running = false;
      // **실행 도중에 폐기됐을 수 있다.** 명령이 화면을 걷어내는 동작일
      // 때가 그렇다 — 로그아웃이나 계정 전환은 라우터를 움직이고, 그러면
      // 그 명령을 소유한 화면이 뜯기면서 `dispose`가 돈다. 돌아온 뒤에
      // 알리면 폐기된 `ChangeNotifier`라 단정 위반으로 터진다.
      //
      // 들을 사람이 이미 없으므로 알릴 이유도 없다. **시작 알림은 그대로
      // 둔다** — 이미 폐기된 명령을 실행하는 것은 호출부의 버그이고,
      // 그 던짐을 `logout_viewmodel_test.dart`가 폐기 전파의 증거로 쓴다.
      if (!_disposed) notifyListeners();
    }
  }
}

/// 인자 없는 [Command].
class Command0<T> extends Command<T> {
  Command0(this._action);

  final CommandAction0<T> _action;

  Future<void> execute() async {
    await _execute(_action);
  }
}

/// 인자 하나짜리 [Command].
class Command1<T, A> extends Command<T> {
  Command1(this._action);

  final CommandAction1<T, A> _action;

  Future<void> execute(A argument) async {
    await _execute(() => _action(argument));
  }
}
