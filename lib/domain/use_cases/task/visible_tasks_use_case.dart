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
  List<Task> call({
    required List<Task> tasks,
    required DateRangeFilter dateFilter,
    required BoardFilter boardFilter,
  }) {
    return tasks
        .where((task) => dateFilter.matches(task) && boardFilter.matches(task))
        .toList();
  }
}
