import '../../../utils/dates.dart';

/// 날짜 선택기(showDatePicker, showDateRangePicker)에 넘기는 선택 가능 범위.
///
/// Flutter의 선택기는 initialDate(또는 initialDateRange의 양 끝)가 이 범위 안에
/// 있다고 단정한다. 범위 밖 값을 넘기면 디버그 빌드가 죽는다. 창을 만드는 쪽과
/// 값을 창 안으로 밀어넣는 쪽을 한곳에 두는 이유가 그것이다 — 호출부마다 각자
/// 다시 유도하다 한 곳이 클램프를 빠뜨리는 일이 이미 한 번 있었다.
///
/// 이 파일에 이것만 남은 이유: 나머지 날짜 헬퍼는 `utils/dates.dart`로
/// 내려갔다(`domain/`도 같은 한 벌을 쓰게 하려고 — 그 파일 머리말 참고).
/// 이 클래스도 코드 수준에서는 순수하지만 `showDatePicker`의 계약 자체이고,
/// 선택기가 없는 레이어에서 쓸 일이 없어 ui에 남긴다.
class PickerDateWindow {
  final DateTime first;
  final DateTime last;

  const PickerDateWindow({required this.first, required this.last});

  /// 오늘을 기준으로 앞뒤 5년.
  ///
  /// 해가 바뀌면 창도 함께 움직인다 — 작년에 고른 값이 올해의 창 밖으로 밀려날
  /// 수 있으므로 선택기에 넘기기 전에 반드시 [clamp]를 거친다.
  ///
  /// [now]를 받는 것은 테스트를 위해서다. 비우면 현재 시각을 쓴다.
  factory PickerDateWindow.aroundToday([DateTime? now]) {
    final today = dateOnly(now ?? DateTime.now());
    return PickerDateWindow(
      first: DateTime(today.year - 5),
      last: DateTime(today.year + 5, 12, 31),
    );
  }

  /// [d]를 창 안으로 밀어넣는다. 창의 양 끝은 포함이다.
  DateTime clamp(DateTime d) {
    if (d.isBefore(first)) return first;
    if (d.isAfter(last)) return last;
    return d;
  }
}
