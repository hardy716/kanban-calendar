import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/group/group_repository.dart';
import '../../../data/repositories/group/invite_repository.dart';
import '../../../domain/models/group/group.dart';
import '../../../domain/models/group/group_member.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../domain/models/group/invite_code.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';

/// [GroupMembersViewModel.setRole]의 인자 묶음.
///
/// `BoardListViewModel.RenameBoardArgs`와 같은 이유로 존재한다 — [Command1]이
/// 인자를 하나만 받고, `(uid, role)`을 뒤집어 넣는 실수가 타입으로 막혀야
/// 한다.
@immutable
class SetMemberRoleArgs {
  const SetMemberRoleArgs({required this.uid, required this.role});

  final String uid;
  final GroupRole role;
}

/// 그룹 멤버·역할·초대 코드 관리 화면의 상태와 명령(Task 11).
///
/// **멤버 목록을 구독하는 하나의 스트림에서 내 역할까지 뽑아낸다** —
/// `myRole`을 생성 시점의 스냅샷으로 받지 않는 이유는, 보고 있는 동안
/// 다른 관리자가 내 역할을 바꾸면(예: 강등) 관리 버튼이 **그 순간**
/// 사라져야 하기 때문이다(규칙이 막는 조작은 화면에서도 사라져야 버그처럼
/// 보이지 않는다는 Task 11의 원칙). 매번 새로 조회하는 대신 이미 구독
/// 중인 멤버 목록에서 내 uid를 찾는 쪽이 — Firestore 쿼리를 추가로 열지
/// 않고도 — 같은 신선도를 준다.
///
/// **코드는 목록으로 보여줄 수 없다.** `firestore.rules`의 `inviteCodes`는
/// `allow list: if false`다 — 코드 자체가 비밀이라 쿼리를 전면 금지한다
/// (`invite_repository.dart`의 머리말). 그래서 [activeInviteCode]는 이
/// 화면에서 **방금 만든 코드 하나**만 들고 있는 로컬 상태다 — 관리자가
/// 이 화면을 다시 열면 과거에 만든 코드는 보이지 않는다. 그 코드를 아직
/// 전달하지 못했다면 새로 하나 더 만들면 된다(기존 코드도 여전히
/// 유효하다 — 폐기하지 않는 한).
class GroupMembersViewModel extends ChangeNotifier {
  GroupMembersViewModel({
    required GroupRepository groupRepository,
    required InviteRepository inviteRepository,
    required this.group,
    required String myUid,
  })  : _groupRepository = groupRepository,
        _inviteRepository = inviteRepository,
        _myUid = myUid {
    setRole = Command1(_setRole);
    removeMember = Command1(_removeMember);
    createInviteCode = Command1(_createInviteCode);
    revokeInviteCode = Command0(_revokeInviteCode);

    _subscription = _groupRepository
        .watchMembers(groupId: group.id)
        .listen(_onMembers, onError: _onStreamError);
  }

  /// 관리 대상 그룹. 화면이 조립 시점에 넘겨준다 — `GroupRepository`에는
  /// "id로 그룹 1건 읽기"가 없다(그룹을 보는 축은 "내 그룹 목록"과 "한
  /// 그룹의 멤버"뿐이다, `GroupRepository`의 머리말). 호출부
  /// (`router.dart`)는 이미 로딩된 `GroupViewModel.myGroups`에서 이
  /// 객체를 찾아 넘긴다.
  final Group group;

  final GroupRepository _groupRepository;
  final InviteRepository _inviteRepository;
  final String _myUid;
  final Logger _log = Logger('GroupMembersViewModel');

  StreamSubscription<List<GroupMember>>? _subscription;
  List<GroupMember> _members = const [];
  bool _loaded = false;
  bool _disposed = false;

  InviteCode? _activeInviteCode;

  late final Command1<void, SetMemberRoleArgs> setRole;
  late final Command1<void, String> removeMember;
  late final Command1<InviteCode, GroupRole> createInviteCode;
  late final Command0<void> revokeInviteCode;

  bool get isLoading => !_loaded;

  /// 지금 이 화면을 보고 있는 사람의 uid. 멤버 행이 "나"인지 가르는 데
  /// 쓴다(`group_members_screen.dart`의 `_MemberActionsMenu`) — 역할
  /// 비교가 아니라 uid 비교여야 하는 이유는, 역할이 같은 다른 관리자와
  /// 나를 혼동하면 안 되기 때문이다.
  String get myUid => _myUid;

  List<GroupMember> get members => List.unmodifiable(_members);

  /// 방금 만든 초대 코드. 화면이 다시 열리면(또는 아직 하나도 안
  /// 만들었으면) null이다 — 클래스 머리말 참고.
  InviteCode? get activeInviteCode => _activeInviteCode;

  /// 멤버 목록에서 내 uid를 찾은 역할. 내가 더는 멤버가 아니면(추방·탈퇴)
  /// null이다 — 그 경우 [amAdmin]도 자연히 false가 되어 관리 UI가 전부
  /// 사라진다.
  GroupRole? get myRole {
    for (final member in _members) {
      if (member.uid == _myUid) return member.role;
    }
    return null;
  }

  bool get amAdmin => myRole == GroupRole.admin;

  /// [uid]가 이 그룹의 소유자인가. 소유자는 누구도(본인 포함) 추방할 수
  /// 없다(Task 11 필수 검증 3, `firestore.rules`의 `groups/{gid}/members`
  /// delete 규칙 `!isGroupOwner(gid, uid)`와 같은 판정).
  bool isOwner(String uid) => uid == group.ownerId;

  void _onMembers(List<GroupMember> members) {
    if (_disposed) return;
    _members = members;
    _loaded = true;
    _notify();
  }

  void _onStreamError(Object error, StackTrace stackTrace) {
    _log.warning('member stream failed for group ${group.id}', error, stackTrace);
  }

  Future<Result<void>> _setRole(SetMemberRoleArgs args) async {
    // **관리자는 자기 역할을 못 바꾼다.** 규칙이 이미 막지만
    // (`request.auth.uid != uid`), 화면에서도 같은 조건을 다시 확인한다 —
    // UI가 그 항목을 비활성으로 그려 눌릴 일이 거의 없어도, 이 가드가
    // 없으면 "거부당하는 요청을 서버에 보내고서야 실패를 안다"는 모양이
    // 되어 버린다(Task 11 필수 검증 2). 마지막 관리자가 스스로를
    // 강등하면 그 그룹에 관리자가 없어진다는 것이 이 제약의 이유다
    // (`firestore.rules` 주석과 같다).
    if (args.uid == _myUid) {
      return Result.error(Exception('자기 역할은 바꿀 수 없다'));
    }
    return _groupRepository.setRole(
      groupId: group.id,
      uid: args.uid,
      role: args.role,
    );
  }

  Future<Result<void>> _removeMember(String uid) async {
    // **소유자는 누구도 추방할 수 없다** — 본인 포함(Task 11 필수 검증
    // 3). 소유자 없는 그룹은 아무도 지울 수 없다는 것이 규칙의 이유이고,
    // 여기서도 같은 조건을 먼저 확인해 서버 왕복 없이 바로 거절한다.
    if (isOwner(uid)) {
      return Result.error(Exception('그룹 소유자는 추방할 수 없다'));
    }
    // 본인 행이면 추방이 아니라 탈퇴다 — Repository 동작은 같지만
    // 호출부의 의도를 메서드 이름으로 남긴다(`GroupRepository.leave`의
    // dartdoc과 같은 이유).
    return uid == _myUid
        ? _groupRepository.leave(groupId: group.id, uid: uid)
        : _groupRepository.removeMember(groupId: group.id, uid: uid);
  }

  Future<Result<InviteCode>> _createInviteCode(GroupRole role) async {
    final result = await _inviteRepository.create(
      groupId: group.id,
      createdBy: _myUid,
      role: role,
    );
    if (result case Ok(:final value)) {
      _activeInviteCode = value;
      _notify();
    }
    return result;
  }

  Future<Result<void>> _revokeInviteCode() async {
    final code = _activeInviteCode;
    if (code == null) {
      return Result.error(Exception('폐기할 코드가 없다'));
    }
    final result = await _inviteRepository.revoke(code.code);
    if (result case Ok()) {
      // 폐기가 **즉시 반영되도록**(Task 11 필수 검증 5) 서버 재조회 없이
      // 로컬 사본의 `revoked`만 바꾼다 — `revoke`는 그 필드 하나만
      // 바꾼다는 계약이 있으므로(`InviteRepository.revoke`의 dartdoc)
      // 다른 필드가 그 사이 바뀌었을 걱정이 없다.
      _activeInviteCode = code.copyWith(revoked: true);
      _notify();
    }
    return result;
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _disposed = true;
    super.dispose();
  }
}
