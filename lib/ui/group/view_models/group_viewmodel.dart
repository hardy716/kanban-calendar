import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/auth/auth_repository.dart';
import '../../../data/repositories/group/group_repository.dart';
import '../../../data/repositories/settings/settings_repository.dart';
import '../../../domain/models/group/board_scope.dart';
import '../../../domain/models/group/group.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../utils/result.dart';

/// 앱 전역으로 하나뿐인 "지금 보고 있는 그룹".
///
/// [PeriodScopeViewModel](`lib/ui/settings/view_models/period_scope_viewmodel.dart`)과
/// 같은 자리다 — 앱 전역 `ChangeNotifier` + 기기 로컬 영속. 보드 목록과
/// (나중에) 칸반·달력이 이 선택을 공유해야 하고, go_router의 각 라우트는
/// 서로의 위젯 트리 바깥에 사는 형제 페이지라서(`routing/router.dart`의
/// 중첩 주석 참고) 공유할 상태는 반드시 `config/dependencies.dart`에서
/// 앱 전역으로 등록해야 화면들이 `context.read()`로 같은 인스턴스를 받는다.
///
/// **`selectedGroupId == null`은 `My`(개인)다.** 유사 그룹으로 다룬다 —
/// 화면과 쿼리가 "지금 개인인가 그룹인가"를 묻는 자리를 여기 하나로 모은다.
///
/// **uid를 직접 받지 않고 [AuthRepository]를 받는다.** 이 ViewModel은
/// `_sharedProviders`에 `lazy:false`로 등록되어 **앱이 뜨자마자** 한 번
/// 만들어진다 — 그 시점에 Firebase 인증은 아직 복원되지 않아
/// `authRepository.userId`가 null일 수 있다(`AuthRepositoryFirebase`는
/// `authStateChanges()`가 돌아와야 로그인 여부를 안다). uid를 인자로 받아
/// 한 번 고정하면 로그인 뒤에도 영영 빈 uid로 그룹을 구독하게 된다. 그래서
/// [AuthRepository]를 **계속 듣는다** — 로그인·로그아웃·다른 계정으로
/// 전환될 때마다 구독을 다시 연다. 이 점이 `PeriodScopeViewModel`과 다른
/// 유일한 이유다: 기간 단위는 계정과 무관한 기기 설정이라 들을 대상이
/// 없었다.
class GroupViewModel extends ChangeNotifier {
  GroupViewModel({
    required GroupRepository groupRepository,
    required SettingsRepository settingsRepository,
    required AuthRepository authRepository,
  })  : _groupRepository = groupRepository,
        _settings = settingsRepository,
        _auth = authRepository {
    // 로그인 상태가 바뀔 때마다 구독을 다시 연다(머리말 참고). dispose에서
    // 반드시 뗀다 — [AuthRepository]도 앱 전역이라, 떼지 않으면 이
    // ViewModel이 사라진 뒤에도(사실상 없지만, 테스트에서는 있다)
    // 리스너가 남는다.
    _auth.addListener(_onAuthChanged);
    _subscribeGroups(_auth.userId);
  }

  final GroupRepository _groupRepository;
  final SettingsRepository _settings;
  final AuthRepository _auth;
  final Logger _log = Logger('GroupViewModel');

  StreamSubscription<List<Group>>? _groupsSubscription;

  /// 지금 그룹 구독이 바라보는 uid. null이면 로그아웃 상태라 구독이 아예
  /// 없다. [_onAuthChanged]가 이 값과 [_auth.userId]를 비교해 "정말
  /// 바뀌었을 때만" 다시 구독한다 — 매번 다시 열면 계정이 그대로인
  /// notifyListeners(이메일 인증 갱신 등)에도 스트림을 끊었다 잇는다.
  String? _subscribedUid;

  List<Group> _myGroups = const [];

  /// 지금 uid에 대한 **첫 스냅샷**이 왔는가. 오기 전까지 [selectedGroupId]는
  /// 후보가 무엇이든 무조건 null이다 — Task 8 필수 검증 2: 그룹 목록이
  /// 아직 로딩 중인 동안 잘못된(또는 아직 확인 안 된) 그룹의 데이터를 한
  /// 프레임도 보여주면 안 된다. My를 보여주는 것은 안전하다 — My는 그
  /// 사람 자신의 데이터이지 **남의** 그룹 데이터가 아니다.
  bool _loaded = false;

  /// 기기에서 읽은 "마지막으로 골랐던" 스코프. 그룹을 가리키는 경우에는
  /// 목록이 그 그룹을 포함하는지 확인되기 전까지 후보일 뿐이다 — 실제로
  /// 쓰는 값은 [scope].
  BoardScope _candidateScope = const MyScope();

  /// 지금 uid의 그룹 목록 구독이 **오류로 끝났다.**
  ///
  /// 이것이 없던 동안 실패는 완전히 조용했다 — [_onStreamError]가 경고만
  /// 찍었고, `_loaded`가 false로 굳어 [isLoading]이 영원히 참이었다. 그러면
  /// [selectedGroupId]는 계약상 늘 null이라, 방금 만든 그룹을 [selectGroup]으로
  /// 골라도 아무 일도 일어나지 않는다. 2026-12-14에 그 상태를 실제로 겪었다:
  /// 규칙 배포 직후 `members` 컬렉션그룹 인덱스가 아직 빌드 중이라 쿼리가
  /// 거부됐는데, 화면에는 "그룹이 없음"과 구별되지 않는 빈 목록만 남았다.
  bool _loadFailed = false;

  bool _disposed = false;

  /// 그룹 목록의 첫 스냅샷이 아직 안 왔다.
  ///
  /// **실패도 로딩의 끝이다** — [_loadFailed]가 서면 이 값은 거짓이 된다.
  /// 영원히 참으로 남으면 [selectedGroupId]가 영원히 null이 된다.
  bool get isLoading => !_loaded;

  /// 그룹 목록을 불러오지 못했다. [retry]로 다시 시도할 수 있다.
  bool get loadFailed => _loadFailed;

  List<Group> get myGroups => List.unmodifiable(_myGroups);

  /// 실제로 보여줄 스코프 — 전체·My·그룹 하나.
  ///
  /// 그룹 후보는 **목록이 확인된 뒤에만** 쓴다. 로딩 중이면(`_loaded ==
  /// false`) 기기에 남은 그룹 후보가 무엇이든 [MyScope]로 떨어지고, 로딩이
  /// 끝난 뒤에도 그 후보가 **지금** 목록에 없으면(추방·탈퇴로 사라졌거나
  /// 처음부터 다른 계정의 그룹이었으면) 오류 없이 조용히 [MyScope]가 된다
  /// — Task 8 필수 검증 1·3의 계약이다.
  ///
  /// **전체는 그 대기에서 면제된다.** 전체가 보여줄 것은 "내 보드 + 내가
  /// 속한 그룹들의 보드"인데, 그룹 목록이 아직 비어 있으면 그냥 내 보드만
  /// 보이고 목록이 도착하면 그룹 보드가 **추가**될 뿐이다. 남의 데이터가
  /// 비칠 위험이 없으므로 기다릴 이유가 없다 — 기다리면 앱을 열 때마다
  /// 전체가 한 번씩 My로 깜빡인다.
  BoardScope get scope {
    final candidate = _candidateScope;
    if (candidate is AllScope) return candidate;
    if (!_loaded) return const MyScope();
    if (candidate is GroupScope) {
      final stillMember = _myGroups.any((g) => g.id == candidate.id);
      return stillMember ? candidate : const MyScope();
    }
    return const MyScope();
  }

  /// 그룹 하나를 보고 있을 때만 그 id. 전체·My는 null이다.
  ///
  /// [scope]에서 유도된다 — "그룹 하나일 때만 의미가 있는" 호출부(멤버
  /// 관리 버튼, 공개범위 변경 등)가 세 갈래 switch를 쓰지 않도록 남겨 둔
  /// 편의 getter다.
  String? get selectedGroupId => scope.groupId;

  /// [selectedGroupId]에서 내 역할. My일 때는 null이다(역할 개념이 없다).
  ///
  /// **별도 조회가 아니라 [_myGroups]에서 직접 찾는다.** 예전에는 그룹이
  /// 바뀔 때만 `GroupRepository.myRole` Future를 한 번 불러 그 결과를
  /// `_selectedRole`에 캐싱했다 — 그런데 `watchMyGroups`는
  /// `groups/*/members` collectionGroup을 구독하는 스트림이라, 다른
  /// 관리자가 **지금 보고 있는 그룹에서 내 역할을 바꾸면**(강등·승격) 그
  /// 멤버 문서 자체가 다시 쓰여 이 스트림이 즉시 다시 흐른다 — 정보는
  /// 이미 도착해 있는데, 그룹을 다시 선택하기 전까지는 캐시가 그것을
  /// 버렸다. 역할이 중요해지는 화면(Task 13의 드래그·추가·수정 게이트)이
  /// 생기면 이 캐시가 "강등된 admin이 계속 admin 버튼을 보는" 버그의
  /// 근원이 된다.
  ///
  /// 그래서 `Group.role`(`watchMyGroups`가 멤버 문서에서 이미 읽은 값을
  /// 실어 보낸다 — 그 모델의 dartdoc 참고)에서 직접 찾는다. [_onGroups]가
  /// 매 스냅샷마다 `notifyListeners`를 부르므로, 이 getter는 구독을
  /// 하나도 더 열지 않고 **다음 스냅샷에서 바로** 최신 값을 돌려준다 —
  /// 신선도가 "설계로" 보장된다(기억해서 다시 조회하는 쪽이 아니라).
  /// `GroupMembersViewModel.myRole`이 이미 같은 방식(멤버 목록 스트림에서
  /// 직접 찾기)으로 신선도를 보장하고 있다.
  GroupRole? get myRole {
    final groupId = selectedGroupId;
    if (groupId == null) return null;
    for (final group in _myGroups) {
      if (group.id == groupId) return group.role;
    }
    return null;
  }

  /// 드롭다운이 전체·My·그룹 중 하나를 고를 때 부른다. 상태를 갖지 않는
  /// 드롭다운을 모델링하므로(Task 9 계약) 유효성 확인은 하지 않는다 — 이
  /// 메서드의 호출부는 [myGroups]에서 고른 값만 넘긴다.
  ///
  /// [myRole]이 [_myGroups]에서 직접 유도되므로(머리말 참고) 여기서 따로
  /// 역할을 비우거나 다시 조회할 필요가 없다 — `_candidateScope`를
  /// 바꾸고 알리면 [scope]와 [myRole] 둘 다 같은 스냅샷에서 일관되게 새
  /// 값을 돌려준다. 예전처럼 "역할을 먼저 null로 비웠다가 비동기로
  /// 채우는" 중간 상태 자체가 없다.
  ///
  /// 같은 스코프를 다시 고르면 **아무것도 하지 않는다** — [BoardScope]가
  /// 값 동등성을 갖는 이유다(그 타입의 머리말 참고).
  Future<void> selectScope(BoardScope next) async {
    if (_candidateScope == next) return;
    _candidateScope = next;
    _notify();

    final result = await _settings.setSelectedBoardScope(next);
    if (result case Error(:final error)) {
      _log.warning('선택한 스코프를 저장하지 못했다 — 다음 실행에서 되돌아간다', error);
    }
  }

  void _onAuthChanged() {
    final uid = _auth.userId;
    if (uid == _subscribedUid) return;
    _subscribeGroups(uid);
  }

  /// [uid]를 위한 그룹 구독을 (다시) 연다. 로그인·로그아웃·계정 전환 모두
  /// 이 경로를 탄다.
  ///
  /// **상태를 먼저 전부 비운다.** 계정을 바꿨는데 이전 계정의 그룹 목록이
  /// 한 프레임이라도 남으면 다른 사람의 그룹이 새 계정 화면에 비치는
  /// 것과 같은 종류의 노출이다 — Task 8의 "로딩 중 잘못된 그룹을 보여주지
  /// 않는다"는 계약을 계정 전환에도 그대로 적용한다.
  void _subscribeGroups(String? uid) {
    _groupsSubscription?.cancel();
    _subscribedUid = uid;
    _myGroups = const [];
    _loaded = false;
    // 다시 여는 동안은 실패 표시를 내린다. 같은 이유로 또 실패하면
    // [_onStreamError]가 곧바로 다시 세운다 — 내려 두는 쪽이 "재시도 중"을
    // 솔직하게 보여 준다.
    _loadFailed = false;
    // 기기에 남은 "마지막으로 골랐던" 스코프를 후보로 다시 집는다. 그것이
    // 그룹이면 아직 **확정이 아니다** — 바로 위에서 `_loaded = false`로 둔
    // 채라 [scope] getter가 로딩 중에는 그 후보를 쓰지 않고 My만 돌려준다
    // (Task 8 필수 검증 2). 목록의 첫 스냅샷이 와서 실제로 내 그룹인지
    // 확인된 뒤에야 반영된다. 전체는 목록에 기대지 않아 즉시 쓰인다.
    //
    // 고른 적이 없으면 My다 — 기본값은 저장소가 아니라 여기서 정한다
    // (`SettingsRepository.selectedBoardScope`의 dartdoc).
    _candidateScope = _settings.selectedBoardScope ?? const MyScope();
    _notify();

    if (uid == null) {
      // 로그아웃 상태 — 구독할 대상이 없다. "로딩 중"이 아니라 "그룹이
      // 없는 My"로 확정한다. 그래야 로그인 화면 뒤에서 이 ViewModel을
      // 미리 만들어 둬도 드롭다운이 영원히 로딩 스피너로 걸리지 않는다.
      _loaded = true;
      _notify();
      return;
    }

    _groupsSubscription = _groupRepository
        .watchMyGroups(uid: uid)
        .listen(_onGroups, onError: _onStreamError);
  }

  void _onGroups(List<Group> groups) {
    _myGroups = groups;
    _loaded = true;
    _notify();
  }

  void _onStreamError(Object error, StackTrace stackTrace) {
    _log.warning('그룹 목록 구독이 실패했다', error, stackTrace);
    // **목록은 비우지 않는다.** 한 번 받아 둔 목록이 있었다면 그대로 둔다 —
    // 실패했다고 화면에서 그룹을 걷어내면 사용자가 보던 자리가 통째로
    // 사라진다. 권한이 정말 사라진 경우의 방어선은 이 목록이 아니라
    // firestore.rules다(그쪽 머리말 참고).
    _loadFailed = true;
    // 실패도 로딩의 끝이다. 이 한 줄이 없으면 [selectedGroupId]가 영원히
    // null로 굳는다([_loadFailed]의 dartdoc 참고).
    _loaded = true;
    _notify();
  }

  /// 실패한 그룹 목록 구독을 다시 연다. [loadFailed]일 때만 의미가 있다.
  ///
  /// **상태를 비우는 것으로는 부족하다** — Firestore 스냅샷 스트림은 오류로
  /// 끝나므로, 구독 자체를 다시 열지 않으면 앱을 재시작하는 것 말고 복구할
  /// 길이 없다. 그래서 [_subscribeGroups]를 그대로 다시 탄다(로그인·계정
  /// 전환이 쓰는 경로와 같다).
  void retry() => _subscribeGroups(_auth.userId);

  /// dispose 뒤에는 알리지 않는다 — `BoardListViewModel._notify`와 같은
  /// 이유다. 진행 중인 `selectGroup`의 await(기기 저장) 뒤가 dispose보다
  /// 늦게 끝날 수 있다.
  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _groupsSubscription?.cancel();
    _auth.removeListener(_onAuthChanged);
    _disposed = true;
    super.dispose();
  }
}
