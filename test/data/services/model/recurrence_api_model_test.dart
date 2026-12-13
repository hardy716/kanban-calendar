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

  test('dayOfMonth가 숫자가 아니면 null로 읽는다 — 던지지 않는다', () {
    // weekly 분기에는 타입 가드가 있었는데 monthly·yearly에는 없어서,
    // 문자열 하나가 스트림 안에서 화면 전체를 날릴 수 있었다.
    expect(recurrenceFromMap({'type': 'monthly', 'dayOfMonth': '10'}), isNull);
    expect(recurrenceFromMap({'type': 'monthly', 'dayOfMonth': true}), isNull);
  });

  test('yearly의 month·day가 숫자가 아니면 null로 읽는다', () {
    expect(
      recurrenceFromMap({'type': 'yearly', 'month': '7', 'day': 16}),
      isNull,
    );
    expect(
      recurrenceFromMap({'type': 'yearly', 'month': 7, 'day': '16'}),
      isNull,
    );
  });

  test('범위를 벗어난 요일은 버리고 유효한 것만 남긴다', () {
    // 부분 손상을 전부 버리는 것보다 쓸 수 있는 만큼 살리는 쪽이 낫다.
    // 이 선택이 의도였음을 테스트로 못 박는다.
    expect(
      recurrenceFromMap({
        'type': 'weekly',
        'weekdays': [1, 3, 5, 99, -2],
      }),
      const Recurrence.weekly(weekdays: {1, 3, 5}),
    );
  });
}
