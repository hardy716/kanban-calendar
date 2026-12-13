import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../../../config/assets.dart';
import '../../../domain/models/board/board.dart';
import '../../../domain/models/group/group.dart';
import '../../../domain/models/group/group_member.dart';
import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';

/// 번들에 든 JSON을 읽어 도메인 모델로 돌려준다.
///
/// compass_app의 `data/services/local/local_data_service.dart`와 같은 자리이고
/// 같은 일을 한다 — `rootBundle`로 asset을 읽고, 파싱해서 도메인 모델을
/// 돌려주는 **상태 없는 Service**다. 데모 빌드의 Repository들이 이것을 쓴다.
///
/// **날짜를 절대값이 아니라 오프셋으로 저장한다.** JSON에 고정 날짜를 박으면
/// 몇 달 뒤 달력이 과거만 가득한 채로 열리고, 방문자는 빈 이번 달을 본다.
/// `createdDaysAgo`·`startDayOffset`·`dueDayOffset`을 읽어 호출 시점 기준으로
/// 환산한다.
///
/// **그룹·멤버십만은 상태를 갖는다.** 위의 `getBoards`/`getTasks`는 호출마다
/// asset을 다시 읽는 순수 함수지만, [groupsById]·[groupMembersByGroupId]는
/// 이 인스턴스가 사는 동안 쌓이는 가변 상태다. 이유는 `GroupRepositoryMemory`와
/// `InviteRepositoryMemory`가 **서로를 모른 채 같은 멤버십을 봐야** 하기
/// 때문이다 — `InviteRepositoryMemory.join()`이 멤버 문서를 만들면
/// `GroupRepositoryMemory.watchMyGroups()`가 그것을 바로 봐야 "코드로
/// 참여했는데 드롭다운에 그룹이 안 뜬다"는 데모 빌드의 구멍이 메워지는데,
/// 두 Repository는 서로를 import할 수 없다(`test/architecture/
/// dependency_rule_test.dart`의 "Repository들은 서로를 모른다" 규칙).
/// `TaskRepositoryMemory`·`BoardRepositoryMemory`가 이미 한 벌의
/// [LocalDataService] 인스턴스를 나눠 쓰는 것과 같은 자리이되, 저 둘은 읽기
/// 전용 시드만 공유하고 각자 전용 상태를 갖는 것과 달리 **이 상태 자체가**
/// 공유된다 — `config/dependencies.dart`가 `GroupRepositoryMemory`·
/// `InviteRepositoryMemory`에 **같은** 인스턴스를 넘겨야 공유가 실제로
/// 일어난다. 테스트 대부분처럼 인자 없이 만든 두 Repository는 각자 기본값
/// (`GroupRepositoryMemory`·`InviteRepositoryMemory`가 내부에서 새로 만드는
/// 전용 [LocalDataService])을 쓰므로 서로 섞이지 않는다.
class LocalDataService {
  LocalDataService({
    required this.ownerId,
    Future<String> Function(String key)? loadAsset,
  }) : _loadAsset = loadAsset ?? rootBundle.loadString;

  /// 읽어 들인 데이터의 소유자. 데모 세션의 uid와 같아야 한다 — 어긋나면
  /// 소유자 필터에 걸려 빈 보드가 열린다.
  ///
  /// 그룹·멤버십 상태는 이 값을 쓰지 않는다 — 그룹은 uid가 아니라 그룹
  /// id로 범위가 정해진다(`GroupRepository.watchMyGroups`의 dartdoc).
  final String ownerId;

  /// 테스트가 번들 없이 끼울 수 있도록 열어 둔다. 기본값은 `rootBundle`이다.
  final Future<String> Function(String key) _loadAsset;

  /// 그룹 id → 그룹. [GroupRepositoryMemory]가 바깥 맵으로 그대로 쓴다.
  final Map<String, Group> groupsById = {};

  /// 그룹 id → (uid → 멤버). [GroupRepositoryMemory]·[InviteRepositoryMemory]
  /// 둘 다 쓴다 — 전자는 그룹의 멤버 목록·내 역할을 읽고, 후자는 [join]에서
  /// 멤버 문서를 만든다.
  final Map<String, Map<String, GroupMember>> groupMembersByGroupId = {};

  /// 그룹·멤버십 쓰기가 일어날 때마다 흘린다. 두 Repository의 watch
  /// 스트림이 이 하나를 같이 구독해야, 한쪽(초대 코드로 가입)의 쓰기가
  /// 다른 쪽(그룹 목록·멤버 목록)의 스트림도 깨운다.
  final StreamController<void> groupChanges =
      StreamController<void>.broadcast(sync: true);

  int _nextGroupId = 1;

  /// Firestore가 그룹 문서 id를 발급하는 것과 같은 자리.
  String nextGroupId() => 'mem-group-${_nextGroupId++}';

  /// [groupChanges]를 닫는다. 이 인스턴스를 명시적으로 공유한 쪽(데모 배선,
  /// 또는 그것을 흉내 내는 테스트)만 부를 책임이 있다 — 기본값으로 각자
  /// 전용 인스턴스를 받은 `GroupRepositoryMemory`/`InviteRepositoryMemory`는
  /// 평범하게 `dispose()`하면 된다. `StreamController.close()`는 두 번
  /// 불러도 안전하므로 두 Repository가 각자 dispose를 불러도 문제없다.
  void dispose() => groupChanges.close();

  Future<List<dynamic>> _readJsonList(String asset) async =>
      jsonDecode(await _loadAsset(asset)) as List<dynamic>;

  /// 자정으로 정규화한 오늘. 오프셋의 기준점이다.
  static DateTime _today(DateTime now) =>
      DateTime(now.year, now.month, now.day);

  Future<List<Board>> getBoards({DateTime? now}) async {
    final at = now ?? DateTime.now();
    final rows = await _readJsonList(Assets.demoBoards);

    return rows.cast<Map<String, dynamic>>().map((row) {
      final color = row['colorValue'] as String?;
      return Board(
        id: row['id'] as String,
        name: row['name'] as String,
        ownerId: ownerId,
        createdAt: at.subtract(Duration(days: row['createdDaysAgo'] as int)),
        // 16진 문자열로 둔다 — JSON 숫자로 적으면 사람이 읽을 때 어떤 색인지
        // 알 수 없고, 리뷰에서 오타를 잡을 수 없다.
        colorValue: color == null ? null : int.parse(color),
      );
    }).toList();
  }

  Future<List<Task>> getTasks({DateTime? now}) async {
    final at = now ?? DateTime.now();
    final today = _today(at);
    final rows = await _readJsonList(Assets.demoTasks);

    DateTime? offset(Object? days) =>
        days == null ? null : today.add(Duration(days: days as int));

    return rows.cast<Map<String, dynamic>>().map((row) {
      return Task(
        id: row['id'] as String,
        boardId: row['boardId'] as String,
        title: row['title'] as String,
        description: row['description'] as String? ?? '',
        status: TaskStatus.values.byName(row['status'] as String),
        startDate: offset(row['startDayOffset']),
        dueDate: offset(row['dueDayOffset']),
        createdAt: at.subtract(Duration(days: row['createdDaysAgo'] as int)),
      );
    }).toList();
  }
}
