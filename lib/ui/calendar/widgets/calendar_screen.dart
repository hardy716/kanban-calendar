import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../routing/routes.dart';
import '../../settings/view_models/theme_viewmodel.dart';
import '../../settings/view_models/locale_viewmodel.dart';
import '../../core/ui/date_labels.dart';
import '../../settings/widgets/app_settings_menu.dart';
import '../view_models/calendar_viewmodel.dart';
import 'calendar_add_button.dart';
import 'calendar_bottom_bar.dart';
import 'calendar_mode_menu.dart';
import 'calendar_view.dart';
import 'unscheduled_button.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 달력 라우트의 화면. Scaffold 조립만 한다 — 모든 데이터 접근은 이 파일이
/// 끌어들이는 위젯들로 넘긴다.
///
/// 라우트는 `Routes.calendarPath`다(`lib/routing/router.dart`). 날짜 이동 버튼은
/// AppBar가 아니라 [CalendarBottomBar] 안에 있다 — 이유는 그 파일의 dartdoc.
///
/// `/calendar`는 최상위 라우트라 `/boards`의 자식이 아니다 — 돌아갈 스택이
/// 없다. `goNamed`로 이동해 왔다면(스택을 REPLACE) pop할 곳도 없으므로
/// AppBar `leading`에 명시적 뒤로가기를 둔다(`board_list_screen.dart`와 같은
/// `go_router` 사용 패턴).
///
/// 이 화면에 Riverpod은 없다. 13a에서 본문만 넘어와 네 개의 바가 아직
/// provider를 읽던 과도기에는 이 화면이 `ConsumerStatefulWidget`이었고 양
/// 방향 브리지(보드 필터 주입, 포커스 되비추기)를 들고 있었다 — 13b에서 그
/// 바들이 모두 [CalendarViewModel]을 받게 되면서 함께 사라졌다. 마지막까지
/// 남아 있던 Riverpod 소비자 [ThemeToggleButton]도 이제 [ThemeViewModel]을
/// 받는 평범한 위젯이다.
///
/// StatefulWidget인 이유는 [CalendarViewModel]의 생명주기 때문이다. 라우터가
/// 라우트를 그릴 때마다 ViewModel을 새로 만들어 넘기므로, 그것을 끊어줄
/// 자리는 이 화면뿐이다 — ViewModel이 Firestore 스트림을 구독하고 있어서
/// 흘려두면 떠난 화면의 리스너가 계속 돈다. Riverpod의 autoDispose가
/// 해주던 일을 여기서 손으로 한다(`kanban_screen.dart`와 같은 모양).
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.viewModel});

  final CalendarViewModel viewModel;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.load.execute();
  }

  @override
  void didUpdateWidget(covariant CalendarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 라우터가 refresh하면 builder가 다시 돌아 새 ViewModel이 들어온다.
    // 옛 것을 여기서 끊지 않으면 그 구독이 그대로 남고, 새 것은 load를
    // 한 번도 실행하지 않아 달력이 영영 비어 보인다.
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.dispose();
      widget.viewModel.load.execute();
    }
  }

  @override
  void dispose() {
    widget.viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: AppLocalizations.of(context).boards,
          onPressed: () => context.goNamed(Routes.boardListName),
        ),
        // 제목만 다시 그린다 — 기준 날짜가 바뀔 때마다 AppBar 전체를 세울
        // 필요는 없다.
        title: ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) => Text(monthYearLabel(
            viewModel.anchor,
            Localizations.localeOf(context).toLanguageTag(),
          )),
        ),
        actions: [
          CalendarModeMenu(viewModel: viewModel),
          AppSettingsMenu(
            themeViewModel: context.read<ThemeViewModel>(),
            localeViewModel: context.read<LocaleViewModel>(),
          ),
          const SizedBox(width: 8),
        ],
        bottom: CalendarBottomBar(viewModel: viewModel),
      ),
      // 가로 방향에서 노치·Dynamic Island 아래로 내용이 들어가지 않게
      // 한다. 좌우만 켠다 — 위는 AppBar가 이미 처리하고, 아래는 홈
      // 인디케이터만큼 본문을 올려 FAB 배치를 건드린다.
      //
      // 플랫폼으로 가르지 않는다. 웹·데스크톱·노치 없는 기기에서는
      // `MediaQuery.padding`이 0이라 이 위젯이 아무것도 하지 않는다.
      //
      // [UnscheduledButton]이 제 안에서 다시 `SafeArea`를 쓰는데, 그쪽은
      // 여기서 이미 소비된 인셋을 보므로 중복으로 밀리지 않는다.
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            UnscheduledButton(viewModel: viewModel),
            Expanded(child: CalendarView(viewModel: viewModel)),
          ],
        ),
      ),
      floatingActionButton: CalendarAddButton(viewModel: viewModel),
    );
  }
}
