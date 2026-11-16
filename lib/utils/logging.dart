import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

/// 루트 로거를 설정한다. `main()`이 한 번 부른다.
///
/// Repository와 ViewModel 거의 전부가 `Logger`로 경고를 남기는데, 루트
/// 리스너가 없으면 그 전부가 조용히 버려진다. compass_app이 main에서
/// 같은 일을 하는 이유가 그것이다.
///
/// **릴리스에서 수위를 낮추는 이유**: `debugPrint`는 이름과 달리 릴리스
/// 빌드에서도 출력하고, 그 출력은 기기의 시스템 로그(logcat·Console.app)에
/// 남아 같은 기기의 다른 앱이나 USB로 붙은 사람이 읽을 수 있다. 지금 이
/// 앱이 이메일이나 비밀번호를 찍는 곳은 없지만, 예외 객체는 그대로
/// 들어가므로 무엇이 섞여 나갈지 미리 알 수 없다. 진단에 쓸모 있는 경고
/// 이상만 남기고 나머지는 디버그에서만 본다.
///
/// [sink]는 테스트가 출력을 가로채는 이음새다.
StreamSubscription<LogRecord> configureLogging({
  required bool verbose,
  void Function(String line)? sink,
}) {
  Logger.root.level = verbose ? Level.ALL : Level.WARNING;
  final write = sink ?? debugPrint;
  return Logger.root.onRecord.listen((record) {
    write('${record.level.name}: ${record.time}: ${record.message}');
  });
}
