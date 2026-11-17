import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../../../config/assets.dart';
import '../../../domain/models/board/board.dart';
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
class LocalDataService {
  LocalDataService({
    required this.ownerId,
    Future<String> Function(String key)? loadAsset,
  }) : _loadAsset = loadAsset ?? rootBundle.loadString;

  /// 읽어 들인 데이터의 소유자. 데모 세션의 uid와 같아야 한다 — 어긋나면
  /// 소유자 필터에 걸려 빈 보드가 열린다.
  final String ownerId;

  /// 테스트가 번들 없이 끼울 수 있도록 열어 둔다. 기본값은 `rootBundle`이다.
  final Future<String> Function(String key) _loadAsset;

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
