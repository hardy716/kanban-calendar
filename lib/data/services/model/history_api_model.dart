import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../domain/models/history/task_history.dart';
import '../../../utils/dates.dart';
import 'firestore_value.dart';

/// 히스토리 문서의 id. **이 함수가 동시성 대책의 전부다.**
///
/// id가 `{seriesId}_{yyyyMMdd}`로 고정돼 있으므로, 전진 패스를 몇 번
/// 돌리든 기기 몇 대가 동시에 돌리든 같은 문서를 덮어쓸 뿐이다. 트랜잭션도
/// 잠금도 필요 없다.
String historyDocId({
  required String seriesId,
  required DateTime occurrenceDate,
}) {
  final d = dateOnly(occurrenceDate);
  final mm = d.month.toString().padLeft(2, '0');
  final dd = d.day.toString().padLeft(2, '0');
  return '${seriesId}_${d.year}$mm$dd';
}

TaskHistory historyFromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) =>
    historyFromData(doc.id, doc.data()!);

/// [historyFromFirestore]의 순수 부분. `boardFromData`와 같은 이유로 뺐다 —
/// `DocumentSnapshot`은 외부 패키지의 `@sealed` 클래스라 테스트에서 가짜를
/// 만들 수 없다.
TaskHistory historyFromData(String id, Map<String, dynamic> data) {
  return TaskHistory(
    id: id,
    // `as String`(nullable 아닌 캐스트)을 그대로 쓰면 seriesId가 없는 문서
    // 하나가 스트림을 통째로 죽인다 — `boardId`·`title`과 같은 이유로 다른
    // 캐스트들과 나란히 가드한다. 빈 문자열은 의미 있는 시리즈를 가리키지
    // 않지만, 이 함수의 계약은 "절대 던지지 않는다"이지 "항상 유효한 값을
    // 돌려준다"가 아니다.
    seriesId: data['seriesId'] as String? ?? '',
    boardId: data['boardId'] as String? ?? '',
    title: data['title'] as String? ?? '',
    occurrenceDate: firestoreDate(data['occurrenceDate']) ?? DateTime(1970),
    // 없으면 미이행이다. 기록이 남았는데 done 키가 없다면 그것은
    // "했는지 모른다"가 아니라 "안 했다"로 본다 — 전진 패스가 항상 쓴다.
    done: data['done'] as bool? ?? false,
  );
}

extension TaskHistoryFirestore on TaskHistory {
  /// `ownerId`는 여기 없다 — 전송 레이어의 소유권 표시이고 Repository가
  /// 붙인다. `TaskFirestore.toFirestore`와 같은 규율이다.
  ///
  /// `groupId`·`minRole`도 같은 이유로 없다 — 그룹 히스토리를 쓰는 코드
  /// (Task 7·12)가 이 맵에 직접 얹는다. `"group:<gid>"` 문자열은
  /// `board_api_model.dart`의 `groupOwnerId` 하나로만 만든다.
  Map<String, dynamic> toFirestore() => {
        'seriesId': seriesId,
        'boardId': boardId,
        'title': title,
        'occurrenceDate': Timestamp.fromDate(dateOnly(occurrenceDate)),
        'done': done,
      };
}
