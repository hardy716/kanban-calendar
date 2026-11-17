// 저장소를 **열지 못했을 때** 앱이 어떻게 되는지를 고정한다.
//
// 이 자리가 중요한 이유: `main()`이 `runApp` **앞에서** 이것을 기다린다.
// 여기서 예외가 올라가면 화면이 아예 뜨지 않아 사용자는 까만 창을 본다 —
// 테마 하나 때문에 앱 전체를 잃는다. 그래서 실패는 예외가 아니라 "설정
// 없음" 상태로 떨어져야 한다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/settings/settings_repository_local.dart';
import 'package:kanban_board/data/services/shared_preferences_service.dart';
import 'package:kanban_board/ui/settings/view_models/theme_viewmodel.dart';
import 'package:kanban_board/utils/result.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('load', () {
    test('정상이면 실제 저장소를 쓴다', () async {
      SharedPreferences.setMockInitialValues({'k': true});

      final service = await SharedPreferencesService.load();

      expect(service.getBool('k'), isTrue);
    });

    test('저장소가 던져도 **예외를 올리지 않는다**', () async {
      // 이 단정이 깨지면 main()이 runApp 전에 죽어 화면이 뜨지 않는다.
      await expectLater(
        SharedPreferencesService.load(
          loader: () async => throw Exception('platform channel down'),
        ),
        completes,
      );
    });

    test('저장소가 던지면 설정 없음 상태로 떨어진다', () async {
      final service = await SharedPreferencesService.load(
        loader: () async => throw Exception('platform channel down'),
      );

      expect(service.getBool('k'), isNull, reason: '읽기는 "저장된 적 없음"이다');
      expect(await service.setBool('k', true), isFalse, reason: '쓰기는 실패다');
    });
  });

  group('unavailable', () {
    test('읽기는 null, 쓰기는 false다', () async {
      final service = SharedPreferencesService.unavailable();

      expect(service.getBool('anything'), isNull);
      expect(await service.setBool('anything', true), isFalse);
    });

    test('그 위의 Repository는 "저장된 적 없음"으로 읽고 쓰기는 실패한다',
        () async {
      // 저장소가 죽어도 Repository 계약은 그대로 지켜져야 한다 —
      // ThemeViewModel이 null을 보고 기본값을 고를 수 있어야 하기 때문이다.
      final repository = SettingsRepositoryLocal(
        preferences: SharedPreferencesService.unavailable(),
      );

      expect(repository.darkMode, isNull);
      expect(await repository.setDarkMode(false), isA<Error<void>>());
    });

    testWidgets('저장소가 죽어도 앱은 기본 테마로 뜨고 토글도 먹는다',
        (tester) async {
      // 끝까지 이어 본다 — Service가 죽은 상태에서 ViewModel이 기본값을
      // 고르고, 토글이 화면에 반영되는지. 저장만 안 될 뿐 앱은 쓸 수 있어야
      // 한다.
      final viewModel = ThemeViewModel(
        settingsRepository: SettingsRepositoryLocal(
          preferences: SharedPreferencesService.unavailable(),
        ),
      );
      addTearDown(viewModel.dispose);

      expect(viewModel.themeMode, ThemeMode.dark, reason: '기본값으로 뜬다');

      await viewModel.toggle();

      expect(viewModel.themeMode, ThemeMode.light, reason: '토글은 먹어야 한다');
    });
  });
}
