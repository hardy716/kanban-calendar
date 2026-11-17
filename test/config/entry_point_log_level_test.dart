// 진입점마다 로그 수위를 **직접** 정하는지 본다.
//
// 수위는 환경이 정하는 값이고 환경은 진입점이다 — compass_app의
// `main_development.dart`·`main_staging.dart`가 각자 `Logger.root.level`을
// 세우는 것과 같은 자리다. 그 결정이 유틸 안으로 숨으면, 진입점을 읽는
// 사람이 자기 빌드가 무엇을 남기는지 알 수 없다.
//
// **compass가 실제로 빠뜨린 것도 함께 막는다.** 그 샘플은 수위만 세우고
// 루트 리스너를 달지 않아서, 앱 전체의 `Logger` 호출이 아무 데도 가지
// 않는다. 우리 `configureLogging`이 리스너까지 다는 이유이고, 새 진입점이
// 그것을 부르지 않으면 같은 구멍이 조용히 생긴다 — 예외도, 빈 화면도,
// 빨간 테스트도 없이 그냥 로그만 사라진다.
//
// 소스를 읽어 검사한다. 진입점은 `runApp`을 부르므로 테스트에서 실행할 수
// 없고, 여기서 보려는 것은 런타임 동작이 아니라 **그 결정이 진입점에 적혀
// 있는가**이기 때문이다. 같은 이유로 `test/architecture/`의 규칙들도
// 소스를 읽는다.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `lib/` 바로 아래의 진입점들. 하위 디렉터리는 보지 않는다 — 진입점은
/// 반드시 여기 놓인다.
List<File> _entryPoints() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList()
  ..sort((a, b) => a.path.compareTo(b.path));

void main() {
  test('진입점을 하나도 찾지 못하면 이 파일은 아무것도 지키지 않는다', () {
    // 비공허성. `lib/` 구조가 바뀌어 선택자가 조용히 빈 집합을 고르면
    // 아래 기대들이 전부 공허하게 초록이 된다.
    expect(
      _entryPoints().map((f) => f.path).toList(),
      containsAll(['lib/main.dart', 'lib/main_demo.dart']),
    );
  });

  test('모든 진입점이 configureLogging을 부른다', () {
    final missing = <String>[];

    for (final file in _entryPoints()) {
      if (!file.readAsStringSync().contains('configureLogging(')) {
        missing.add(file.path);
      }
    }

    expect(
      missing,
      isEmpty,
      reason: '진입점이 로깅을 설정하지 않으면 Repository·ViewModel의 '
          '`Logger` 호출이 전부 조용히 버려진다. compass_app이 바로 그 '
          '상태다(수위만 세우고 리스너를 달지 않는다):\n${missing.join('\n')}',
    );
  });

  test('각 진입점이 수위를 직접 적는다', () {
    // `configureLogging(level: ...)`에 무엇을 넘기는지가 진입점에 보여야
    // 한다. 유틸이 `kReleaseMode`를 몰래 보던 때로 되돌아가면 여기서 걸린다.
    final missing = <String>[];

    for (final file in _entryPoints()) {
      final source = file.readAsStringSync();
      if (!source.contains('configureLogging(level:')) {
        missing.add(file.path);
      }
    }

    expect(missing, isEmpty,
        reason: '수위를 인자로 넘기지 않는 진입점이 있다:\n${missing.join('\n')}');
  });

  test('실제 자격으로 도는 진입점은 릴리스에서 수위를 낮춘다', () {
    // `main.dart`만의 규칙이다. `debugPrint`는 릴리스에서도 출력하고 그
    // 출력은 기기 시스템 로그에 남으므로, Firebase에 실제로 붙는 빌드는
    // 경고 이상만 남겨야 한다. 데모에는 샐 자격이 없어 해당하지 않는다.
    final source = File('lib/main.dart').readAsStringSync();

    expect(
      source,
      contains('configureLogging(level: kReleaseMode ? Level.WARNING'),
      reason: 'lib/main.dart가 릴리스에서 수위를 낮추지 않는다 — 예외 '
          '객체에 무엇이 섞여 나갈지 모르는 채로 기기 시스템 로그에 남는다.',
    );
  });
}
