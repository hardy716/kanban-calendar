import 'package:flutter/material.dart';

import '../../core/localization/generated/app_localizations.dart';
import '../view_models/locale_viewmodel.dart';
import '../view_models/theme_viewmodel.dart';

/// 어떤 설정을 건드리는 메뉴 항목인가.
enum _Setting { theme, locale }

/// AppBar의 설정 메뉴 — 테마와 언어를 함께 담는다.
///
/// **왜 아이콘 버튼 둘이 아니라 메뉴 하나인가.** AppBar의 가로 예산이 이미
/// 다 차 있다. 달력 AppBar는 `leading(56) + CalendarModeMenu(48) +
/// 이 버튼(48) + SizedBox(8) + middleSpacing(32) = 192`를 쓰고, 남는
/// `W - 192`가 월/연 제목의 슬롯이다. 지원 최소 폭 360px에서 그 슬롯은
/// 168px이고, 2020~2060년 492개 라벨이 실제 Pretendard로 전부 그 안에
/// 들어간다는 것을 `test/ui/calendar/month_label_width_test.dart`가 못
/// 박는다 — 320px을 포기하고 360px을 최소로 올린 결정이 그 보증이다.
///
/// 언어 버튼을 하나 더 두면 예산이 232가 되고 슬롯은 128px로 줄어, 가장 긴
/// 라벨(실측 'October 2026' = 129.9px)부터 말줄임으로 잘린다. 즉 버튼을
/// 더하는 선택은 그 결정을 조용히 되돌린다. 두 설정을 한 버튼에 합치면
/// 예산이 **그대로 192**다.
///
/// 트레이드오프: 테마 전환이 1탭에서 2탭으로 늘어난다. 같은 이유로 같은
/// 값을 치른 선례가 바로 옆에 있다 — [CalendarModeMenu]가 192px짜리
/// `SegmentedButton`을 48px 메뉴로 바꾸면서 모드 전환을 2탭으로 만들었다.
///
/// 로그인 화면은 이 메뉴를 쓰지 않는다. AppBar가 없어 폭 압박도 없고,
/// 거기서 필요한 것은 언어 하나다 — `LoginScreen`의 머리말 참고.
class AppSettingsMenu extends StatelessWidget {
  const AppSettingsMenu({
    super.key,
    required this.themeViewModel,
    required this.localeViewModel,
  });

  final ThemeViewModel themeViewModel;
  final LocaleViewModel localeViewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // 지금 **그려지고 있는** 로케일이다. ViewModel의 `locale`은 사용자가
    // 고른 적이 없으면 null이고(그때는 기기 설정이 쓰인다), 그 사실은
    // 화면만 안다.
    final current = Localizations.localeOf(context);
    final isKorean = current.languageCode == 'ko';

    // 두 ViewModel을 함께 듣는다 — 테마가 바뀌면 아이콘과 항목 문구가,
    // 언어가 바뀌면 메뉴 전체가 다시 그려져야 한다.
    return ListenableBuilder(
      listenable: Listenable.merge([themeViewModel, localeViewModel]),
      builder: (context, _) => PopupMenuButton<_Setting>(
        icon: const Icon(Icons.settings_outlined),
        tooltip: l10n.settings,
        onSelected: (setting) => switch (setting) {
          _Setting.theme => themeViewModel.toggle(),
          _Setting.locale => localeViewModel.toggle(current),
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            value: _Setting.theme,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                  themeViewModel.isDark ? Icons.light_mode : Icons.dark_mode),
              // 누르면 **무엇이 되는지**를 적는다. 지금 상태를 적으면
              // ("다크 모드") 그것이 현재 값인지 누르면 갈 곳인지 모른다.
              title: Text(
                  themeViewModel.isDark ? l10n.lightMode : l10n.darkMode),
            ),
          ),
          PopupMenuItem(
            value: _Setting.locale,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              // 국기를 쓰지 않는다 — 국기는 언어가 아니라 국가를 뜻한다.
              leading: const Icon(Icons.translate),
              title:
                  Text(isKorean ? l10n.switchToEnglish : l10n.switchToKorean),
            ),
          ),
        ],
      ),
    );
  }
}
