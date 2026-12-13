import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';
import 'firestore_value.dart';
import 'recurrence_api_model.dart';

Task taskFromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
  final data = doc.data()!;
  // `as Map?`은 값이 null이 아니면서 Map도 아닐 때(예: 문서가 깨져서
  // 'recurrence'에 문자열이 들어간 경우) CastError로 던진다. `is Map` 확인을
  // 먼저 거치는 이유가 그것이다 — 여기서 던지면 recurrenceFromMap의
  // "모르는 값엔 절대 던지지 않는다"는 보장이 호출되기도 전에 깨진다.
  final rawRecurrence = data['recurrence'];
  return Task(
    id: doc.id,
    title: data['title'] as String,
    description: data['description'] as String? ?? '',
    status: TaskStatus.values.firstWhere(
      (s) => s.name == data['status'],
      orElse: () => TaskStatus.backlog,
    ),
    boardId: data['boardId'] as String? ?? '',
    startDate: firestoreDate(data['startDate']),
    dueDate: firestoreDate(data['dueDate']),
    createdAt: firestoreDate(data['createdAt']) ?? DateTime.now(),
    updatedAt: firestoreDate(data['updatedAt']),
    recurrence: recurrenceFromMap(
      rawRecurrence is Map ? rawRecurrence.cast<String, dynamic>() : null,
    ),
    recurrenceUntil: firestoreDate(data['recurrenceUntil']),
  );
}

extension TaskFirestore on Task {
  /// `ownerId`와 마찬가지로 `groupId`·`minRole`도 이 파일에는 없다 — 둘 다
  /// Task 모델이 아니라 전송 레이어의 그룹 소유 표시다. 그룹 태스크를 쓰는
  /// 코드(Task 7·12)는 이 맵에 세 필드를 직접 얹는다. `"group:<gid>"`
  /// 문자열은 `board_api_model.dart`의 `groupOwnerId`가 유일하게 만든다 —
  /// 여기서 따로 조립하면 그 단일 창구가 깨진다.
  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'description': description,
      'status': status.name,
      'boardId': boardId,
      'startDate': startDate != null ? Timestamp.fromDate(startDate!) : null,
      'dueDate': dueDate != null ? Timestamp.fromDate(dueDate!) : null,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
      // null도 **명시적으로 쓴다.** 반복을 해제하는 수정이 이 키를 빠뜨리면
      // update()가 병합이라 기존 규칙이 살아남는다.
      'recurrence': recurrence?.toFirestoreMap(),
      'recurrenceUntil': recurrenceUntil != null
          ? Timestamp.fromDate(recurrenceUntil!)
          : null,
    };
  }
}
