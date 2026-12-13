import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';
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
    startDate: (data['startDate'] as Timestamp?)?.toDate(),
    dueDate: (data['dueDate'] as Timestamp?)?.toDate(),
    createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    recurrence: recurrenceFromMap(
      rawRecurrence is Map ? rawRecurrence.cast<String, dynamic>() : null,
    ),
    recurrenceUntil: (data['recurrenceUntil'] as Timestamp?)?.toDate(),
  );
}

extension TaskFirestore on Task {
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
