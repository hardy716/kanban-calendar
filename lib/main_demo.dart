import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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

  configureLogging(verbose: !kReleaseMode);

  // initializeFirebase()가 없다. 데모는 네트워크를 전혀 쓰지 않는다.

  final preferences = await SharedPreferencesService.load();

  runApp(
    MultiProvider(
      providers: providersLocal(sharedPreferencesService: preferences),
      child: const MyApp(),
    ),
  );
}
