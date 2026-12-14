import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

/// 루트 로거에 리스너를 달고 수위를 [level]로 맞춘다. `main()`이 한 번 부른다.
///
/// Repository와 ViewModel 거의 전부가 `Logger`로 경고를 남기는데, 루트
/// 리스너가 없으면 그 전부가 조용히 버려진다. compass_app은 진입점에서
/// `Logger.root.level`만 세우고 리스너는 달지 않는데, 그래서 그 샘플의
/// 로그는 실제로 아무 데도 가지 않는다 — 수위만 따라하고 리스너는 단다.
///
/// **[level]을 받는 이유**: 얼마나 시끄러울지는 환경이 정하는 값이고, 환경은
/// 진입점이다. compass의 `main_development.dart`·`main_staging.dart`가 각자
/// `Logger.root.level`을 세우는 것과 같은 자리를 지킨다. 여기서
/// `kReleaseMode`를 직접 보면 그 결정이 유틸 안에 숨어, 진입점을 읽는 사람이
/// 자기 빌드가 무엇을 남기는지 알 수 없다.
///
/// 수위를 고를 때의 판단 근거: `debugPrint`는 이름과 달리 릴리스 빌드에서도
/// 출력하고, 그 출력은 기기의 시스템 로그(logcat·Console.app)에 남아 같은
/// 기기의 다른 앱이나 USB로 붙은 사람이 읽을 수 있다. 지금 이 앱이 이메일이나
/// 비밀번호를 찍는 곳은 없지만 예외 객체는 그대로 들어가므로, 무엇이 섞여
/// 나갈지 미리 알 수 없다. 실제 자격으로 도는 빌드는 진단에 쓸모 있는 경고
/// 이상만 남긴다([Level.WARNING]).
///
/// [sink]는 테스트가 출력을 가로채는 이음새다.
StreamSubscription<LogRecord> configureLogging({
  required Level level,
  void Function(String line)? sink,
}) {
  Logger.root.level = level;
  final write = sink ?? debugPrint;
  return Logger.root.onRecord.listen((record) {
    write('${record.level.name}: ${record.time}: ${record.message}');
    // 원인과 스택도 찍는다. 이걸 빠뜨리고 있었다 — 저장소 전체가
    // `_log.warning('...', error, stackTrace)` 꼴로 실패를 기록하는데
    // 메시지만 출력하면 "뭔가 실패했다"만 남는다. 실제로 그룹 목록 구독이
    // 실패했을 때 원인을 알 수 없어 한참을 헤맸다.
    //
    // `test/architecture/dependency_rule_test.dart`가 "열여섯 군데가 버리던
    // 스택트레이스도 살아났다"고 적어 둔 것과 같은 선이다 — 분류가 원인을
    // 보존해도 출력이 버리면 소용이 없다.
    if (record.error != null) write('  원인: ${record.error}');
    if (record.stackTrace != null) write('  ${record.stackTrace}');
  });
}
