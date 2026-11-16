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
      notifyListeners();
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
