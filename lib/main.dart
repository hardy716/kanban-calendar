import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'config/dependencies.dart';
import 'data/repositories/auth/auth_repository.dart';
import 'data/repositories/task/task_repository.dart';
import 'data/services/firebase_init.dart';
import 'data/services/shared_preferences_service.dart';
import 'domain/use_cases/task/advance_recurring_tasks_use_case.dart';
import 'routing/router.dart';
import 'ui/core/localization/generated/app_localizations.dart';
import 'ui/core/ui/recurrence_advancer.dart';
import 'ui/settings/view_models/locale_viewmodel.dart';
import 'ui/core/localization/timeago_locales.dart';
import 'ui/core/themes/theme.dart';
import 'ui/settings/view_models/theme_viewmodel.dart';
import 'utils/logging.dart';
import 'utils/result.dart';

/// 반복 전진 패스가 쓴다. `AdvanceRecurringTasksUseCase`와 이름 체계를
/// 맞춘다 — 거기는 UseCase 안의 실패를 로그로 남기고, 여기는 그 앞
/// 단계(`loadAll` 자체의 실패)를 남긴다. 둘 다 사용자에게 보여주지
/// 않는다 — 배경 작업이고 다음 실행에서 같은 일을 다시 시도하면 된다.
final Logger _recurrenceAdvanceLog = Logger('RecurrenceAdvance');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 수위는 **진입점이 정한다** — compass의 `main_development.dart`·
  // `main_staging.dart`와 같은 자리다. 이쪽은 실제 자격으로 Firebase에
  // 붙는 빌드라, 릴리스에서는 경고 이상만 남긴다(이유는
  // `configureLogging`의 dartdoc). 디버그로 돌릴 때는 전부 본다.
  configureLogging(level: kReleaseMode ? Level.WARNING : Level.ALL);

  await initializeFirebase();

  // 테마를 첫 프레임부터 올바르게 그리려면 설정이 runApp 전에 손에 있어야
  // 한다. 여기서 기다리지 않고 ViewModel이 비동기로 읽으면, 기본 테마로
  // 한 프레임 그린 뒤 저장된 테마로 바뀌는 깜빡임이 보인다.
  //
  // `load`는 던지지 않는다. runApp 앞에서 던지면 화면이 아예 뜨지 않아
  // 사용자가 까만 창을 보는데, 테마 하나 때문에 앱 전체를 잃는 것은 맞바꿀
  // 가치가 없다 — 저장소를 열지 못하면 기본값으로 뜨고 로그만 남는다.
  final preferences = await SharedPreferencesService.load();

  // DI 컨테이너는 이제 하나다. `ProviderScope`를 겹쳐 두고 Riverpod과
  // 공존했던 기간이 여기서 끝난다.
  //
  // 그 `ProviderScope`가 들고 있던 `retry: appRetryPolicy`는 한동안 함께
  // 사라져 있었다 — provider에 대응물이 없어서다. 지금은
  // `data/repositories/retry.dart`로 되살아났고, 자리가 Repository 안으로
  // 내려간 덕에 옛 정책보다 낫다: 거기서는 실패가 이미 `AppError`로
  // 분류돼 있어 영구적 실패(permission-denied)를 재시도 대상에서 빼고,
  // 멱등이 아닌 `add`도 제외할 수 있다.
  runApp(
    MultiProvider(
      // 배선은 전부 `lib/config/dependencies.dart`에 있다 — 공식 구조의
      // 유일한 DI 지점이다.
      providers: providersFirebase(sharedPreferencesService: preferences),
      child: const MyApp(),
    ),
  );
}

/// 앱 루트.
///
/// compass_app처럼 `main.dart`가 직접 들고 있다 — 라우터가 `lib/routing/`으로
/// 옮겨가고 Riverpod 리스너가 사라진 뒤 `app/app.dart`에는 남을 일이 없었다.
///
/// 인증 변화를 라우터에 잇는 코드가 더 이상 여기 없다. 옛 `MyApp`은 그 일을
/// 하려고 [AuthRepository]에 손으로 리스너를 달고 `router.refresh()`를
/// 불렀는데, 이제 `router(authRepository)`가 그것을 `refreshListenable`로
/// 받는다.
///
/// 그래도 `StatefulWidget`인 이유는 라우터를 **한 번만** 만들기 위해서다.
/// 테마 토글이 [ThemeViewModel]을 통해 이 위젯을 다시 그리는데, build에서
/// `router(...)`를 부르면 그때마다 새 `GoRouter`가 생겨 보고 있던 화면이
/// `initialLocation`으로 되돌아간다.
class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    // 보드 카드와 태스크 카드의 "3일 전"이 쓴다. 등록 전에 부르면 던지지
    // 않고 **영어로 폴백하므로** 첫 프레임보다 앞서야 한다 — 늦으면 한국어
    // 화면에 'a day ago'가 한 프레임 남고, 아무 예외도 뜨지 않는다.
    registerTimeagoLocales();
    // provider는 initState에서의 read를 허용한다 — 듣지 않고 한 번 꺼내
    // 쓰는 자리다.
    _router = router(context.read<AuthRepository>());
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 테마는 provider의 [ThemeViewModel]에서 온다 — `context.watch`로
    // 듣는다. MaterialApp 전체가 다시 그려져야 하는 변화라 범위를 좁힐
    // 이유가 없다(토글 버튼만 다시 그려서는 테마가 바뀌지 않는다).
    final themeMode = context.watch<ThemeViewModel>().themeMode;
    // null이면 기기 언어를 따른다 — 사용자가 고른 적이 없다는 뜻이다.
    final locale = context.watch<LocaleViewModel>().locale;

    // `MaterialApp.router`를 감싼다 — 라우터 안쪽 화면과 무관하게 앱
    // 전체에 한 번 일어나야 하는 일이라, 특정 화면의 ViewModel이 아니라
    // 여기서 돈다. `RecurrenceAdvancer`의 dartdoc 참고.
    return RecurrenceAdvancer(
      onAdvance: () async {
        // 세션이 없으면 할 일이 없다. 로그인 전에 Repository를 건드리면
        // Firestore 보안 규칙이 ownerId 필터 없는 쿼리를 permission-denied로
        // 거부한다.
        final ownerId = context.read<AuthRepository>().userId;
        if (ownerId == null) return;

        // await 전에 전부 꺼내 둔다 — await 뒤에 context.read를 부르면
        // "await 사이에 context를 쓰지 말라"는 분석기 경고가 뜬다. 위젯이
        // 그 사이 사라져도(앱 종료) context가 가리키는 element가 더 이상
        // 유효하지 않을 수 있어서다.
        final taskRepository = context.read<TaskRepository>();
        final advanceRecurringTasks =
            context.read<AdvanceRecurringTasksUseCase>();

        final tasks = await taskRepository.loadAll(ownerId: ownerId);
        switch (tasks) {
          case Ok(value: final list):
            await advanceRecurringTasks(
              ownerId: ownerId,
              tasks: list,
              today: DateTime.now(),
            );
          case Error(:final error):
            // 던지지 않는다 — 배경 작업이고, 다음 실행에서 같은 일을 다시
            // 시도하면 된다. 그래도 로그는 남긴다: 완전히 삼키면 반복
            // 전진이 영영 안 도는 것과 "오늘은 전진할 것이 없었다"를
            // 구분할 수 없다.
            _recurrenceAdvanceLog.warning('loadAll failed for $ownerId: $error');
        }
      },
      child: MaterialApp.router(
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        debugShowCheckedModeBanner: false,
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeMode,
        routerConfig: _router,
      ),
    );
  }
}
