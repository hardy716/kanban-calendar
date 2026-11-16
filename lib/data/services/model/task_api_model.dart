import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';

Task taskFromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
  final data = doc.data()!;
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
    };
  }
}
