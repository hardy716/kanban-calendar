// 릴리스에서 로그 수위를 낮추는 정책의 게이트.
//
// `debugPrint`는 이름과 달리 릴리스 빌드에서도 출력하고, 그 출력은 기기의
// 시스템 로그에 남는다. 지금 이 앱이 이메일·비밀번호를 찍는 곳은 없지만
// 예외 객체는 그대로 들어가므로, 릴리스에서는 경고 이상만 남긴다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/utils/logging.dart';
import 'package:logging/logging.dart';

void main() {
  late List<String> lines;

  setUp(() => lines = []);

  /// 리스너와 전역 레벨을 원복한다 — 루트 로거는 테스트 사이에 공유된다.
  void configure({required bool verbose}) {
    final sub = configureLogging(verbose: verbose, sink: lines.add);
    addTearDown(() {
      sub.cancel();
      Logger.root.level = Level.ALL;
    });
  }

  test('verbose면 info도 남는다', () {
    configure(verbose: true);

    Logger('t').info('조용한 소식');
    Logger('t').warning('시끄러운 소식');

    expect(lines, hasLength(2));
  });

  test('verbose가 아니면 info는 버리고 warning만 남긴다', () {
    configure(verbose: false);

    Logger('t').fine('아주 조용함');
    Logger('t').info('조용한 소식');
    Logger('t').warning('시끄러운 소식');

    expect(lines, hasLength(1));
    expect(lines.single, contains('시끄러운 소식'));
  });

  test('severe는 릴리스에서도 남는다 — 진단을 잃으면 안 된다', () {
    configure(verbose: false);

    Logger('t').severe('터졌다');

    expect(lines.single, contains('터졌다'));
  });

  test('줄에는 수위와 메시지가 들어간다', () {
    configure(verbose: true);

    Logger('t').warning('본문');

    expect(lines.single, startsWith('WARNING: '));
    expect(lines.single, endsWith('본문'));
  });
}
