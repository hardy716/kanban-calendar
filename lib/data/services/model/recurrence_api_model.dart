import '../../../domain/models/task/recurrence.dart';

/// [Recurrence] ↔ Firestore Map.
///
/// `type` 판별자를 쓴다. freezed의 union은 Dart 쪽 표현이고, Firestore에
/// 저장되는 모양은 이 파일이 단독으로 정한다 — 나중에 생성자 이름을 바꿔도
/// 저장된 문서가 그대로 읽히도록.
///
/// **모르는 값에 절대 던지지 않는다.** 구버전 앱이 신버전 문서를 읽을 때
/// 예외로 죽으면 화면 전체가 날아간다. 모르면 null이고, 그 태스크는 반복이
/// 아닌 평범한 태스크로 보인다.
Recurrence? recurrenceFromMap(Map<String, dynamic>? data) {
  if (data == null) return null;

  switch (data['type']) {
    case 'daily':
      return const Recurrence.daily();

    case 'weekly':
      final raw = data['weekdays'];
      if (raw is! List) return null;
      // 범위를 벗어난 요일(99, -2 등)은 버리고 유효한 것만 남긴다 — 부분
      // 손상을 전부 버리는 것보다 쓸 수 있는 만큼 살리는 쪽이 낫다.
      final weekdays = raw.whereType<num>().map((n) => n.toInt()).toSet()
        ..removeWhere((d) => d < DateTime.monday || d > DateTime.sunday);
      // 빈 집합은 "매주 아무 요일도 아님"이라 반복이 성립하지 않는다.
      if (weekdays.isEmpty) return null;
      return Recurrence.weekly(weekdays: weekdays);

    case 'monthly':
      final day = _asInt(data['dayOfMonth']);
      if (day == null || day < 1 || day > 31) return null;
      return Recurrence.monthly(dayOfMonth: day);

    case 'yearly':
      final month = _asInt(data['month']);
      final day = _asInt(data['day']);
      if (month == null || day == null) return null;
      if (month < 1 || month > 12 || day < 1 || day > 31) return null;
      return Recurrence.yearly(month: month, day: day);

    default:
      return null;
  }
}

/// 숫자로 읽을 수 있으면 int로, 아니면 null.
///
/// `as num?`을 그냥 쓰면 값이 null이 아니면서 숫자도 아닐 때(문자열·불리언·
/// 리스트) CastError로 던진다. 바로 위 `weekly` 분기가 `is! List`로 막는 것과
/// 같은 이유로 여기서도 막아야 한다 — 이 파일의 머리말이 선언한 "모르는 값에
/// 절대 던지지 않는다"가 깨지면, 스트림이 문서마다 이 함수를 도는 구조라
/// 화면 전체가 날아간다.
int? _asInt(Object? value) => value is num ? value.toInt() : null;

extension RecurrenceFirestore on Recurrence {
  Map<String, dynamic> toFirestoreMap() => switch (this) {
        DailyRecurrence() => {'type': 'daily'},
        WeeklyRecurrence(:final weekdays) => {
            'type': 'weekly',
            // 정렬해서 쓴다 — Set의 순서는 보장되지 않고, 정렬돼 있어야
            // 콘솔에서 문서를 눈으로 읽을 때 비교가 된다.
            'weekdays': weekdays.toList()..sort(),
          },
        MonthlyRecurrence(:final dayOfMonth) => {
            'type': 'monthly',
            'dayOfMonth': dayOfMonth,
          },
        YearlyRecurrence(:final month, :final day) => {
            'type': 'yearly',
            'month': month,
            'day': day,
          },
      };
}
