import '../../models/filter/board_filter.dart';
import '../../models/filter/date_range_filter.dart';
import '../../models/task/task.dart';

/// 필터를 통과한 태스크만 골라낸다.
///
/// UseCase인 이유는 ViewModel 둘이 같은 규칙을 재사용하기 때문이다 —
/// 공식 가이드가 UseCase를 두라는 세 번째 조건이다. 칸반은 보드 하나
/// 안에서 날짜로 거르고, 달력은 보드 경계를 넘어 보드 선택으로 거른다.
/// 두 규칙을 각자 ViewModel에 복사해 두면 한쪽만 고치는 길이 열린다.
///
/// Riverpod을 모른다 — 평범한 인자를 받아 평범한 리스트를 돌려준다.
/// 그래서 ViewModel 없이도, `ProviderContainer` 없이도 테스트된다.
class VisibleTasksUseCase {
  const VisibleTasksUseCase();

  /// 두 필터를 **모두** 통과한 태스크를, 입력 순서 그대로 돌려준다.
  ///
  /// 정렬하지 않는 것이 중요하다 — 필터 바의 개수 표시와 본문이 같은
  /// 리스트를 봐야 숫자가 어긋나지 않고, 순서는 원본(Repository의 최신순)이
  /// 정한다.
  ///
  /// 필터 하나만 쓰고 싶으면 다른 쪽에 빈 필터를 넘기면 된다 — 빈
  /// [DateRangeFilter]와 빈 [BoardFilter]는 둘 다 "제약 없음"이다.
  /// 특히 빈 [BoardFilter]는 "전체 보드"이지 "보드 없음"이 아니다:
  /// 뒤집으면 필터를 건드린 적 없는 사용자에게 화면이 비어 보인다.
  ///
  /// [includeUndated]가 true면 시작일·마감일이 둘 다 없는 태스크를 날짜
  /// 필터와 **무관하게** 통과시킨다. 칸반의 상시 기간 스코프가 쓴다 —
  /// 스코프는 항상 켜져 있으므로 그렇게 하지 않으면 날짜 없는 할 일이
  /// 영영 사라지는데, backlog의 본체가 바로 그것이다.
  ///
  /// [DateRangeFilter.matches] 자체는 고치지 않는다. 사용자가 **명시적으로**
  /// 고른 범위("이 기간 일정만 보기")와 상시 스코프는 의미가 다르고,
  /// 판정 로직을 바꾸면 그 테스트의 전제가 무너진다. 보드 필터는 날짜
  /// 예외와 무관하게 늘 적용된다.
  List<Task> call({
    required List<Task> tasks,
    required DateRangeFilter dateFilter,
    required BoardFilter boardFilter,
    bool includeUndated = false,
  }) {
    return tasks.where((task) {
      if (!boardFilter.matches(task)) return false;
      if (includeUndated && task.startDate == null && task.dueDate == null) {
        return true;
      }
      return dateFilter.matches(task);
    }).toList();
  }
}
