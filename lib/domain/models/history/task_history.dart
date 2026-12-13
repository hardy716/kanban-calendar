import 'package:freezed_annotation/freezed_annotation.dart';

part 'task_history.freezed.dart';

/// 지나간 반복 회차 1건.
///
/// 태스크가 아니다 — 칸반 열에 올라오지 않고, 드래그되지 않으며, 상태를
/// 갖지 않는다. 달력의 과거 계층과 나중의 리캡이 읽는 **기록**이다.
///
/// [title]과 [boardId]를 들고 있는 것은 비정규화다. 나중에 태스크 제목을
/// 바꾸거나 지워도 "지난달에 뭘 했나"는 **그때의** 제목을 보여줘야 하고,
/// 달력이 조인 없이 바 하나를 그릴 수 있어야 한다.
@freezed
sealed class TaskHistory with _$TaskHistory {
  const factory TaskHistory({
    /// `{seriesId}_{yyyyMMdd}`. 결정적이라 같은 회차를 두 번 기록할 수 없다.
    required String id,
    required String seriesId,
    required String boardId,
    required String title,
    required DateTime occurrenceDate,
    required bool done,
  }) = _TaskHistory;
}
