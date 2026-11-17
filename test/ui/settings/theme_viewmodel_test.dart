// 테마 ViewModel의 게이트. 옛 `AppThemeNotifier`(Riverpod)가 지던 계약을
// 그대로 이어받고, 거기에 **영속**이 붙었다.
//
// 영속이 붙기 전까지 이 파일은 "앱을 다시 켜면 dark로 돌아온다"를 사실로
// 고정하고 있었다. 그건 기본값이 dark인 것과 구분되지 않는 단정이라,
// 저장이 깨져도 초록이었다 — 실제로 macOS에서 토글 후 재시작해 확인했을 때
// 다크로 돌아온 것을 "유지됐다"로 잘못 읽은 적이 있다. 이제는 저장된 값과
// 기본값을 **다르게** 두고 본다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/settings/view_models/theme_viewmodel.dart';

import '../../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

ThemeViewModel _viewModel({bool? saved}) => ThemeViewModel(
      settingsRepository: InMemorySettingsRepository(darkMode: saved),
    );

void main() {
  group('초기값', () {
    test('저장된 값이 없으면 dark다 — 옛 AppThemeNotifier.build()와 같다', () {
      final viewModel = _viewModel();
      addTearDown(viewModel.dispose);

      expect(viewModel.themeMode, ThemeMode.dark);
      expect(viewModel.isDark, isTrue);
    });

    test('저장된 값이 light면 light로 시작한다', () {
      // 기본값이 dark이므로, 이 단정이 통과하려면 저장된 값을 **실제로**
      // 읽었어야 한다. 기본값과 같은 값으로 단정하면 읽지 않아도 통과한다.
      final viewModel = _viewModel(saved: false);
      addTearDown(viewModel.dispose);

      expect(viewModel.themeMode, ThemeMode.light);
    });

    test('저장된 값이 dark면 dark로 시작한다', () {
      final viewModel = _viewModel(saved: true);
      addTearDown(viewModel.dispose);

      expect(viewModel.themeMode, ThemeMode.dark);
    });

    test('생성자는 저장소에 쓰지 않는다', () {
      // 읽기만 해야 한다. 여기서 쓰면 사용자가 토글한 적도 없는데
      // "설정된 적 없음"이 "dark를 골랐음"으로 굳어, 나중에 기본값을
      // 바꿔도 기존 사용자에게 적용되지 않는다.
      final settings = InMemorySettingsRepository();
      final viewModel = ThemeViewModel(settingsRepository: settings);
      addTearDown(viewModel.dispose);

      expect(settings.writes, 0);
      expect(settings.darkMode, isNull);
    });
  });

  group('toggle', () {
    test('모드를 뒤집고 정확히 한 번 알린다', () async {
      final viewModel = _viewModel();
      addTearDown(viewModel.dispose);

      var notifications = 0;
      viewModel.addListener(() => notifications++);

      await viewModel.toggle();

      expect(viewModel.themeMode, ThemeMode.light);
      expect(viewModel.isDark, isFalse);
      // 한 번보다 많으면 MaterialApp이 테마를 두 번 다시 세운다.
      expect(notifications, 1);
    });

    test('두 번 하면 출발한 모드로 돌아온다', () async {
      final viewModel = _viewModel();
      addTearDown(viewModel.dispose);

      final start = viewModel.themeMode;

      await viewModel.toggle();
      await viewModel.toggle();

      expect(viewModel.themeMode, start);
      expect(viewModel.themeMode, ThemeMode.dark);
    });

    test('ThemeMode.system으로는 갈 수 없다 — 두 모드만 왕복한다', () async {
      final viewModel = _viewModel();
      addTearDown(viewModel.dispose);

      // 다섯 번 뒤집어도 system은 나오지 않는다. 지금의 MaterialApp은
      // themeMode를 이 값으로 그대로 쓰므로, system이 섞여 들어오면
      // 토글 버튼의 아이콘과 실제 테마가 어긋날 수 있다.
      for (var i = 0; i < 5; i++) {
        await viewModel.toggle();
        expect(viewModel.themeMode, isNot(ThemeMode.system));
      }
    });

    test('뒤집은 값을 저장한다', () async {
      final settings = InMemorySettingsRepository();
      final viewModel = ThemeViewModel(settingsRepository: settings);
      addTearDown(viewModel.dispose);

      await viewModel.toggle();

      expect(settings.darkMode, isFalse);
      expect(settings.writes, 1, reason: '토글 한 번에 쓰기도 한 번이어야 한다');
    });

    test('저장이 끝나기 전에 화면이 먼저 바뀐다', () async {
      // 디스크 쓰기 한 번 때문에 버튼이 굳으면 안 된다. await 없이 부른
      // 직후의 상태를 본다.
      final viewModel = _viewModel();
      addTearDown(viewModel.dispose);

      final pending = viewModel.toggle();

      expect(viewModel.themeMode, ThemeMode.light);
      await pending;
    });

    test('저장이 실패해도 이번 실행의 테마는 바뀐 채로 남는다', () async {
      // 되돌리면 사용자가 누른 것이 눈앞에서 취소되는데, 사용자가 할 수
      // 있는 일은 없다. 다음 실행에서 되돌아갈 뿐이고 그건 로그에 남는다.
      final settings = InMemorySettingsRepository()
        ..failWith = Exception('disk full');
      final viewModel = ThemeViewModel(settingsRepository: settings);
      addTearDown(viewModel.dispose);

      await viewModel.toggle();

      expect(viewModel.themeMode, ThemeMode.light);
      expect(settings.darkMode, isNull, reason: '실패했는데 저장됐다');
    });
  });
}
