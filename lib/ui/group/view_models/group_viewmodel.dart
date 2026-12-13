import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/auth/auth_repository.dart';
import '../../../data/repositories/group/group_repository.dart';
import '../../../data/repositories/settings/settings_repository.dart';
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

  /// 기기에서 읽은 "마지막으로 골랐던" 그룹 id. 목록이 그것을 포함하는지
  /// 확인되기 전까지는 후보일 뿐이다 — 실제로 쓰는 값은 [selectedGroupId].
  String? _candidateGroupId;

  GroupRole? _selectedRole;

  /// [_selectedRole]이 지금 가리키는(또는 조회 중인) groupId. 그룹을
  /// 연달아 바꾸면 먼저 보낸 `myRole` 조회가 나중에 끝나 역할을 덮어쓸 수
  /// 있다 — 이 값과 조회 당시의 groupId를 비교해 더 최근 요청만 반영한다.
  String? _roleForGroupId;

  bool _disposed = false;

  /// 그룹 목록의 첫 스냅샷이 아직 안 왔다.
  bool get isLoading => !_loaded;

  List<Group> get myGroups => List.unmodifiable(_myGroups);

  /// 실제로 보여줄 선택된 그룹. null이면 My(개인)다.
  ///
  /// 로딩 중(`_loaded == false`)이면 기기에 남은 후보가 무엇이든 항상
  /// null이다. 로딩이 끝난 뒤에는 그 후보가 **지금** 목록에 있을 때만
  /// 쓰고, 없으면(추방·탈퇴로 사라졌으면, 또는 처음부터 다른 계정의
  /// 그룹이었으면) 오류 없이 조용히 null로 떨어진다 — Task 8 필수 검증
  /// 1·3의 계약이다.
  String? get selectedGroupId {
    if (!_loaded) return null;
    final candidate = _candidateGroupId;
    if (candidate == null) return null;
    final stillMember = _myGroups.any((g) => g.id == candidate);
    return stillMember ? candidate : null;
  }

  /// [selectedGroupId]에서 내 역할. 그룹이 막 바뀐 직후 조회가 끝나기
  /// 전에는 null이다 — My일 때도 null이다(역할 개념이 없다).
  GroupRole? get myRole => _selectedRole;

  /// 드롭다운이 그룹을 고르거나 My로 되돌릴 때 부른다. 상태를 갖지 않는
  /// 드롭다운을 모델링하므로(Task 9 계약) 유효성 확인은 하지 않는다 — 이
  /// 메서드의 유일한 호출부는 [myGroups]에서 고른 값만 넘긴다.
  Future<void> selectGroup(String? groupId) async {
    if (_candidateGroupId == groupId) return;
    _candidateGroupId = groupId;
    // 역할은 그룹이 바뀌는 순간 **즉시** 비운다. 비우지 않으면 옛 그룹의
    // 역할이 한 프레임 동안 새 groupId와 짝지어진 것처럼 보여, 그 값을
    // 보고 구독을 다시 여는 화면(보드 목록)이 새 그룹을 옛 역할의
    // `minRole` 필터로 잘못 구독할 수 있다.
    _selectedRole = null;
    _roleForGroupId = null;
    _notify();
    unawaited(_refreshRole());

    final result = await _settings.setSelectedGroupId(groupId);
    if (result case Error(:final error)) {
      _log.warning('선택한 그룹을 저장하지 못했다 — 다음 실행에서 되돌아간다', error);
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
    _selectedRole = null;
    _roleForGroupId = null;
    // 기기에 남은 "마지막으로 골랐던" 그룹을 후보로 다시 집는다. 아직
    // **확정이 아니다** — 바로 위에서 `_loaded = false`로 둔 채라
    // [selectedGroupId] getter가 로딩 중에는 이 값을 쓰지 않고 null만
    // 돌려준다(Task 8 필수 검증 2). 목록의 첫 스냅샷이 와서 이 후보가
    // 실제로 내 그룹인지 확인된 뒤에야 반영된다.
    _candidateGroupId = _settings.selectedGroupId;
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
    unawaited(_refreshRole());
  }

  void _onStreamError(Object error, StackTrace stackTrace) {
    _log.warning('그룹 목록 구독이 실패했다', error, stackTrace);
  }

  /// [selectedGroupId]가 가리키는 그룹에서 내 역할을 다시 읽는다.
  Future<void> _refreshRole() async {
    final groupId = selectedGroupId;
    if (groupId == _roleForGroupId) return;

    _roleForGroupId = groupId;
    if (groupId == null) {
      _selectedRole = null;
      _notify();
      return;
    }

    _selectedRole = null;
    _notify();

    final uid = _auth.userId;
    if (uid == null) return; // 조회 사이 로그아웃됐다 — _subscribeGroups가 이미 정리했다.

    final result = await _groupRepository.myRole(groupId: groupId, uid: uid);
    // 그 사이 더 최근 요청(다른 그룹 선택, 또는 계정 전환)이 있었으면
    // 이 결과는 낡았다 — 버린다.
    if (groupId != _roleForGroupId) return;

    switch (result) {
      case Ok(:final value):
        _selectedRole = value;
      case Error(:final error):
        _log.warning('선택된 그룹의 내 역할을 읽지 못했다', error);
        _selectedRole = null;
    }
    _notify();
  }

  /// dispose 뒤에는 알리지 않는다 — `BoardListViewModel._notify`와 같은
  /// 이유다. 비동기 콜백(`_refreshRole`의 await 뒤)이 dispose보다 늦게
  /// 끝날 수 있다.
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
