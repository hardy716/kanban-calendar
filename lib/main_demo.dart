import 'package:flutter/material.dart';
import 'package:logging/logging.dart';
import 'package:provider/provider.dart';

import 'config/dependencies.dart';
import 'data/services/shared_preferences_service.dart';
import 'main.dart';
import 'utils/logging.dart';

/// 데모 빌드의 진입점.
///
/// ```bash
/// flutter build web --release -t lib/main_demo.dart
/// ```
///
/// `main.dart`와 **다른 줄은 둘뿐이다** — Firebase를 초기화하지 않고,
/// `providersFirebase` 대신 `providersLocal`을 쓴다. 앱 루트([MyApp])도
/// 라우터도 화면도 전부 같은 것을 그대로 쓴다.
///
/// 런타임 분기가 아니라 **진입점을 나누는** 쪽을 골랐다. 운영 번들에 데모
/// 코드와 `if (demo)`가 섞이지 않고, 두 빌드가 서로의 동작에 영향을 줄 수
/// 없다. 배선이 `config/dependencies.dart` 한 곳에 모여 있어서 가능한 선택이다.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 데모는 릴리스에서도 **전부** 남긴다. `main.dart`가 수위를 낮추는 이유는
  // 실제 자격·사용자 데이터가 로그에 섞여 기기 시스템 로그로 새는 것인데,
  // 이 빌드에는 샐 것이 없다 — Firebase에 붙지 않고, 네트워크를 쓰지 않고,
  // 데이터는 브라우저 메모리에만 있다. 대신 데모를 열어 본 사람이 devtools
  // 에서 앱이 무엇을 하는지 그대로 읽을 수 있다. 그게 포트폴리오에서는
  // 더 쓸모 있다.
  configureLogging(level: Level.ALL);

  // initializeFirebase()가 없다. 데모는 네트워크를 전혀 쓰지 않는다.

  final preferences = await SharedPreferencesService.load();

  runApp(
    MultiProvider(
      providers: providersLocal(sharedPreferencesService: preferences),
      child: const MyApp(),
    ),
  );
}
