import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'firebase_options.dart';

/// Firebase 초기화 헬퍼
///
/// main() 함수에서 runApp() 전에 호출해야 합니다.
/// ```dart
/// void main() async {
///   await initializeFirebase();
///   runApp(const MyApp());
/// }
/// ```
Future<void> initializeFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (kDebugMode) {
      print('✅ Firebase initialized successfully');
    }
  } catch (e) {
    if (kDebugMode) {
      print('❌ Firebase initialization failed: $e');
    }
    rethrow;
  }
}
