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
      final weekdays = raw.whereType<num>().map((n) => n.toInt()).toSet()
        ..removeWhere((d) => d < DateTime.monday || d > DateTime.sunday);
      // 빈 집합은 "매주 아무 요일도 아님"이라 반복이 성립하지 않는다.
      if (weekdays.isEmpty) return null;
      return Recurrence.weekly(weekdays: weekdays);

    case 'monthly':
      final day = (data['dayOfMonth'] as num?)?.toInt();
      if (day == null || day < 1 || day > 31) return null;
      return Recurrence.monthly(dayOfMonth: day);

    case 'yearly':
      final month = (data['month'] as num?)?.toInt();
      final day = (data['day'] as num?)?.toInt();
      if (month == null || day == null) return null;
      if (month < 1 || month > 12 || day < 1 || day > 31) return null;
      return Recurrence.yearly(month: month, day: day);

    default:
      return null;
  }
}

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
