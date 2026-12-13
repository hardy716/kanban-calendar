// [PeriodScopeViewModel]의 계약을 검증한다.
//
// 가짜 Repository는 `InMemorySettingsRepository`(테스트용 대역, SettingsRepository
// 계약 자체는 test/data/repositories/settings_repository_test.dart가 따로
// 본다)를 그대로 쓴다. 계획서는 `test/helpers/fake_settings_repository.dart`를
// 상정했지만 그 파일은 없다 — 이 저장소의 실제 대역은 여기 하나이고, 이미
// `writes` 카운터와 `failWith` 실패 주입을 갖고 있어 새로 만들 이유가 없다.
// `writes`는 "총 쓰기 횟수"지만 이 ViewModel은 `setPeriodUnit`만 부르므로
// 이 테스트 안에서는 그대로 "setPeriodUnit 호출 횟수"로 읽을 수 있다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/filter/period_scope.dart';
import 'package:kanban_board/ui/settings/view_models/period_scope_viewmodel.dart';

import '../data/repositories/settings_repository_test.dart'
    show InMemorySettingsRepository;

void main() {
  test('저장된 단위가 없으면 월로 시작한다', () {
    final vm = PeriodScopeViewModel(
      settingsRepository: InMemorySettingsRepository(),
      today: DateTime(2026, 12, 16),
    );
    expect(vm.scope.unit, PeriodUnit.month);
  });

  test('저장된 단위를 복원한다', () {
    final vm = PeriodScopeViewModel(
      settingsRepository: InMemorySettingsRepository(periodUnit: PeriodUnit.week),
      today: DateTime(2026, 12, 16),
    );
    expect(vm.scope.unit, PeriodUnit.week);
  });

  test('기준일은 항상 오늘로 시작한다 — 저장된 단위가 있어도 그렇다', () {
    final vm = PeriodScopeViewModel(
      settingsRepository: InMemorySettingsRepository(periodUnit: PeriodUnit.year),
      today: DateTime(2026, 12, 16),
    );
    expect(vm.scope.anchor, DateTime(2026, 12, 16));
  });

  test('단위를 바꾸면 그 단위를 저장하고, 기준일은 있던 자리에 그대로 둔다', () async {
    // 한때 이 테스트가 반대를 기대했다(단위를 바꾸면 기준일이 오늘로
    // 되돌아간다) — 그 기대가 틀렸다. 달력에서 3월을 보다가 주 단위로
    // 바꾸면 기대하는 것은 "오늘이 든 주"가 아니라 "3월 안의, 보고 있던
    // 자리가 든 주"다. "과거에 열려 있으면 안 된다"는 걱정은 기준일이
    // 영속되지 않는다는 사실과 goToToday()가 이미 책임진다.
    final settings = InMemorySettingsRepository();
    final vm = PeriodScopeViewModel(
      settingsRepository: settings,
      today: DateTime(2026, 12, 16),
    );
    vm.shift(5); // 기준일을 멀리 보낸다
    final movedAnchor = vm.scope.anchor;
    expect(movedAnchor, isNot(DateTime(2026, 12, 16)));

    await vm.setUnit(PeriodUnit.week);

    expect(settings.periodUnit, PeriodUnit.week, reason: '단위는 저장한다');
    expect(vm.scope.anchor, movedAnchor,
        reason: '기준일은 건드리지 않는다 — 단위 전환이 "오늘로" 가는 제스처가 아니다');
  });

  test('같은 단위를 다시 고르면 저장도 알림도 없다', () async {
    // 월로 시작한 상태에서 다시 월을 고르는 경우. 계획서의 코드는
    // `if (_scope.unit == unit) return;`로 조기 반환한다 — 중복 호출을
    // 조용히 무시하는지 여기서 못 박는다.
    final settings = InMemorySettingsRepository();
    final vm = PeriodScopeViewModel(
      settingsRepository: settings,
      today: DateTime(2026, 12, 16),
    );
    vm.shift(2);
    final anchorBefore = vm.scope.anchor;
    var notified = 0;
    vm.addListener(() => notified++);

    await vm.setUnit(PeriodUnit.month); // 이미 month다

    expect(settings.writes, 0, reason: '같은 단위면 저장을 부르지 않는다');
    expect(notified, 0, reason: '같은 단위면 리스너를 깨우지 않는다');
    expect(vm.scope.anchor, anchorBefore,
        reason: '조기 반환이므로 기준일도 그대로다');
  });

  test('shift는 단위를 저장하지 않는다 — 기준일은 영속 대상이 아니다', () {
    final settings = InMemorySettingsRepository();
    final vm = PeriodScopeViewModel(
      settingsRepository: settings,
      today: DateTime(2026, 12, 16),
    );

    vm.shift(1);

    expect(settings.writes, 0);
  });

  test('goToToday()로 기준일을 오늘로 되돌린다 — 단위는 바뀌지 않는다', () {
    final vm = PeriodScopeViewModel(
      settingsRepository: InMemorySettingsRepository(periodUnit: PeriodUnit.week),
      today: DateTime(2026, 12, 16),
    );
    vm.shift(3);

    vm.goToToday();

    expect(vm.scope.anchor, DateTime(2026, 12, 16));
    expect(vm.scope.unit, PeriodUnit.week);
  });

  test('변경이 리스너에게 정확히 한 번씩 알려진다', () async {
    final vm = PeriodScopeViewModel(
      settingsRepository: InMemorySettingsRepository(),
      today: DateTime(2026, 12, 16),
    );
    var notified = 0;
    vm.addListener(() => notified++);

    vm.shift(1);
    expect(notified, 1, reason: 'shift 한 번에 알림도 한 번');

    vm.goToToday();
    expect(notified, 2, reason: 'goToToday 한 번에 알림도 한 번');

    await vm.setUnit(PeriodUnit.week);
    expect(notified, 3, reason: 'setUnit 한 번에 알림도 한 번');
  });

  test('저장이 실패해도 던지지 않고 화면 상태는 이미 바뀐 채로 남는다', () async {
    final settings = InMemorySettingsRepository()
      ..failWith = Exception('disk full');
    final vm = PeriodScopeViewModel(
      settingsRepository: settings,
      today: DateTime(2026, 12, 16),
    );

    await vm.setUnit(PeriodUnit.year); // 던지지 않아야 한다

    expect(vm.scope.unit, PeriodUnit.year,
        reason: '저장 실패가 메모리의 스코프를 되돌리지 않는다 — 테마·언어와 같다');
    expect(settings.periodUnit, isNull,
        reason: '저장 자체는 실패했으니 Repository에는 반영되지 않는다');
  });

  test('focus는 단위와 기준일을 한 번에 정하고 저장한다', () async {
    final settings = InMemorySettingsRepository();
    final vm = PeriodScopeViewModel(
      settingsRepository: settings,
      today: DateTime(2026, 12, 16),
    );

    await vm.focus(unit: PeriodUnit.day, anchor: DateTime(2026, 12, 20, 13, 30));

    expect(vm.scope.unit, PeriodUnit.day);
    expect(vm.scope.anchor, DateTime(2026, 12, 20), reason: '시각 성분은 버린다');
    expect(settings.periodUnit, PeriodUnit.day);
  });

  test('focus는 단위가 같아도 항상 알린다 — setUnit의 조기 반환과 다르다', () async {
    // focus는 "날짜를 탭해 그 날로 간다"는 경로라 단위가 같아도(월 보던 중
    // 같은 달의 다른 날을 탭해도) 기준일은 바뀌어야 한다. setUnit처럼
    // "단위가 같으면 전부 무시"하면 기준일 이동이 조용히 사라진다.
    final vm = PeriodScopeViewModel(
      settingsRepository: InMemorySettingsRepository(),
      today: DateTime(2026, 12, 16),
    );
    var notified = 0;
    vm.addListener(() => notified++);

    await vm.focus(unit: PeriodUnit.month, anchor: DateTime(2026, 12, 20));

    expect(notified, 1);
    expect(vm.scope.anchor, DateTime(2026, 12, 20));
  });

  test(
      '실사용 시나리오: 오늘에서 멀리 옮긴 뒤 월→주로 바꾸면 창은 그 자리를 '
      '품는다(오늘이 든 주가 아니다)', () {
    // 2026-12-16은 수요일, 그 주는 12-13~12-19다(period_scope_test.dart와
    // 같은 전제). 거기서 3개월을 앞으로 보내 2027-3-16(화요일)에 둔다.
    final vm = PeriodScopeViewModel(
      settingsRepository: InMemorySettingsRepository(),
      today: DateTime(2026, 12, 16),
    );
    vm.shift(3); // month 단위로 3개월 전진 — 2027-3-16
    final movedAnchor = vm.scope.anchor;
    expect(movedAnchor, DateTime(2027, 3, 16));

    vm.setUnit(PeriodUnit.week);

    // 기준일 자체가 그대로인 것만으로는 부족하다 — toRange()가 실제로
    // "그 자리가 든 주"를 돌려주는지, 창 경계로 직접 확인한다. 이 단정은
    // setUnit이 기준일을 건드리는 회귀도, toRange()의 주 경계 계산이
    // 틀어지는 회귀도 둘 다 잡는다.
    final window = vm.scope.toRange();
    expect(window.from, DateTime(2027, 3, 14), reason: '2027-3-16이 든 주의 일요일');
    expect(window.to, DateTime(2027, 3, 20), reason: '같은 주의 토요일');

    // 대조군: "오늘이 든 주"(12/13~12/19)가 아니다 — 되돌아갔다면 이
    // 범위가 나왔을 것이다.
    expect(window.from, isNot(DateTime(2026, 12, 13)));
    expect(window.to, isNot(DateTime(2026, 12, 19)));
  });

  test('_today는 주입된 값이다 — 실제 시계를 읽지 않는다', () {
    final fixedToday = DateTime(2030, 1, 1);
    final vm = PeriodScopeViewModel(
      settingsRepository: InMemorySettingsRepository(),
      today: fixedToday,
    );

    expect(vm.today, fixedToday);
    expect(vm.scope.anchor, fixedToday);

    vm.shift(10);
    vm.goToToday();
    expect(vm.scope.anchor, fixedToday, reason: 'goToToday도 같은 주입된 오늘로 돌아간다');
  });
}
