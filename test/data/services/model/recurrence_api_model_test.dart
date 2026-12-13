import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/services/model/recurrence_api_model.dart';
import 'package:kanban_board/domain/models/task/recurrence.dart';

void main() {
  const cases = <String, Recurrence>{
    'daily': Recurrence.daily(),
    'weekly': Recurrence.weekly(weekdays: {1, 3, 5}),
    'monthly': Recurrence.monthly(dayOfMonth: 10),
    'yearly': Recurrence.yearly(month: 7, day: 16),
  };

  cases.forEach((name, recurrence) {
    test('$name은 왕복한다', () {
      final map = recurrence.toFirestoreMap();
      expect(recurrenceFromMap(map), recurrence);
    });
  });

  test('null 맵은 null로 읽는다 — 반복이 아닌 태스크', () {
    expect(recurrenceFromMap(null), isNull);
  });

  test('모르는 type은 null로 읽는다 — 미래 버전이 쓴 값에 터지지 않는다', () {
    // 구버전이 신버전 문서를 읽을 때 예외로 죽으면 화면 전체가 날아간다.
    // 반복을 모르는 평범한 태스크로 취급하는 쪽이 낫다.
    expect(recurrenceFromMap({'type': 'hourly'}), isNull);
  });

  test('weekdays가 비어 있으면 null로 읽는다', () {
    expect(recurrenceFromMap({'type': 'weekly', 'weekdays': <int>[]}), isNull);
  });
}
