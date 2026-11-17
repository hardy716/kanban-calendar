import 'package:flutter/material.dart';

import '../../core/localization/generated/app_localizations.dart';
import '../view_models/locale_viewmodel.dart';
import 'app_settings_menu.dart';

/// 한국어 ↔ 영어 전환 버튼. **로그인 화면 전용이다.**
///
/// 로그인한 뒤의 화면들은 이 버튼을 쓰지 않는다 — 거기서는 [AppSettingsMenu]
/// 가 테마와 함께 언어를 담는다. 둘을 따로 둔 이유는 AppBar의 가로 예산이고,
/// 그 계산은 [AppSettingsMenu]의 머리말에 적혀 있다.
///
/// 로그인 화면은 AppBar가 없어 그 압박을 받지 않는다. 그리고 거기서 필요한
/// 설정은 언어 하나다 — 기본 테마로도 화면은 읽히지만, 읽을 수 없는 언어는
/// 막힌 문이다. 한국어 사용자가 앱을 처음 열었을 때 바꿀 길이 있어야 한다.
class LocaleToggleButton extends StatelessWidget {
  const LocaleToggleButton({super.key, required this.viewModel});

  final LocaleViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    // 지금 **그려지고 있는** 로케일이다. 사용자가 아직 고른 적이 없으면
    // ViewModel의 `locale`은 null이고 기기 설정이 쓰이고 있으므로, 그
    // 사실은 화면만 안다 — 그것을 받지 않으면 첫 탭이 엉뚱한 방향으로 간다.
    final current = Localizations.localeOf(context);
    final isKorean = current.languageCode == 'ko';
    final l10n = AppLocalizations.of(context);

    return IconButton(
      // 아이콘이 아니라 글자를 쓴다 — 국기는 언어가 아니라 국가를 뜻하고,
      // 지구본은 "어느 언어로 바뀌는지"를 말해 주지 못한다. 로그인 화면에는
      // 다른 버튼이 없어서 아이콘 하나만으로는 무엇을 하는 버튼인지
      // 짐작할 단서가 적다.
      icon: Text(
        isKorean ? 'EN' : '한',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
      ),
      tooltip: isKorean ? l10n.switchToEnglish : l10n.switchToKorean,
      onPressed: () => viewModel.toggle(current),
    );
  }
}
