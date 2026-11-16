import '../domain/models/board/board.dart';
import '../domain/models/task/task.dart';
import '../domain/models/task/task_status.dart';

/// 데모 빌드가 처음 보여줄 내용.
///
/// **오늘을 기준으로 상대 날짜를 쓴다.** 고정 날짜를 박으면 몇 달 뒤 달력이
/// 과거만 가득한 채로 열리고, 방문자는 빈 이번 달을 보게 된다.
///
/// 배치 의도: 칸반은 다섯 칼럼이 고루 차 보여야 하고, 달력은 이번 달에
/// 막대가 겹쳐 쌓인 줄이 적어도 하나 있어야 줄 배치가 눈에 띈다. 날짜 없는
/// 태스크도 둘 남겨 "미배치" 시트가 비어 보이지 않게 한다.
class DemoData {
  const DemoData._();

  static const ownerId = 'demo-user';

  static List<Board> boards(DateTime now) => [
        Board(
          id: 'demo-board-product',
          name: '제품 개발',
          ownerId: ownerId,
          createdAt: now.subtract(const Duration(days: 40)),
          colorValue: 0xFF4C9A6A,
        ),
        Board(
          id: 'demo-board-study',
          name: '학습',
          ownerId: ownerId,
          createdAt: now.subtract(const Duration(days: 20)),
          colorValue: 0xFF3F7FD6,
        ),
        Board(
          id: 'demo-board-life',
          name: '개인',
          ownerId: ownerId,
          createdAt: now.subtract(const Duration(days: 8)),
          colorValue: 0xFFC2803A,
        ),
      ];

  static List<Task> tasks(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    DateTime day(int offset) => today.add(Duration(days: offset));

    return [
      // ── 제품 개발 — 다섯 상태를 모두 채운다 ──
      _task(
        id: 'demo-task-1',
        board: 'demo-board-product',
        title: '결제 플로우 재설계',
        description: '장바구니에서 결제까지 3단계로 줄인다. 이탈 지점은 2단계.',
        status: TaskStatus.inProgress,
        start: day(-3),
        due: day(4),
        created: now.subtract(const Duration(days: 12)),
      ),
      _task(
        id: 'demo-task-2',
        board: 'demo-board-product',
        title: '검색 응답 300ms 아래로',
        description: '인덱스가 빠진 쿼리 두 개를 먼저 본다.',
        status: TaskStatus.inReview,
        start: day(-5),
        due: day(1),
        created: now.subtract(const Duration(days: 15)),
      ),
      _task(
        id: 'demo-task-3',
        board: 'demo-board-product',
        title: '온보딩 빈 화면 채우기',
        status: TaskStatus.ready,
        start: day(2),
        due: day(6),
        created: now.subtract(const Duration(days: 6)),
      ),
      _task(
        id: 'demo-task-4',
        board: 'demo-board-product',
        title: '릴리스 노트 자동 생성',
        status: TaskStatus.backlog,
        created: now.subtract(const Duration(days: 4)),
      ),
      _task(
        id: 'demo-task-5',
        board: 'demo-board-product',
        title: '이미지 업로드 재시도',
        status: TaskStatus.done,
        start: day(-9),
        due: day(-2),
        created: now.subtract(const Duration(days: 18)),
      ),
      _task(
        id: 'demo-task-6',
        board: 'demo-board-product',
        title: '로그인 리다이렉트 오동작',
        description: '만료된 세션으로 딥링크를 열면 빈 화면이 된다.',
        status: TaskStatus.fix,
        start: day(-1),
        due: day(2),
        created: now.subtract(const Duration(days: 2)),
      ),

      // ── 학습 ──
      _task(
        id: 'demo-task-7',
        board: 'demo-board-study',
        title: 'Flutter 공식 아키텍처 가이드 정독',
        status: TaskStatus.done,
        start: day(-14),
        due: day(-7),
        created: now.subtract(const Duration(days: 20)),
      ),
      _task(
        id: 'demo-task-8',
        board: 'demo-board-study',
        title: 'Firestore 보안 규칙 테스트 작성',
        description: '에뮬레이터에 실제 요청을 쏘는 쪽으로.',
        status: TaskStatus.inProgress,
        start: day(-2),
        due: day(5),
        created: now.subtract(const Duration(days: 9)),
      ),
      _task(
        id: 'demo-task-9',
        board: 'demo-board-study',
        title: 'Dart 3 sealed class 정리',
        status: TaskStatus.backlog,
        created: now.subtract(const Duration(days: 3)),
      ),

      // ── 개인 ──
      _task(
        id: 'demo-task-10',
        board: 'demo-board-life',
        title: '러닝 주 3회',
        status: TaskStatus.inProgress,
        start: day(-6),
        due: day(8),
        created: now.subtract(const Duration(days: 7)),
      ),
      _task(
        id: 'demo-task-11',
        board: 'demo-board-life',
        title: '치과 예약',
        status: TaskStatus.ready,
        start: day(3),
        due: day(3),
        created: now.subtract(const Duration(days: 1)),
      ),
      // 날짜 없음 — 달력의 "미배치" 시트에 모인다.
      _task(
        id: 'demo-task-12',
        board: 'demo-board-life',
        title: '책장 정리',
        status: TaskStatus.backlog,
        created: now.subtract(const Duration(days: 5)),
      ),
    ];
  }

  static Task _task({
    required String id,
    required String board,
    required String title,
    required TaskStatus status,
    required DateTime created,
    String description = '',
    DateTime? start,
    DateTime? due,
  }) =>
      Task(
        id: id,
        boardId: board,
        title: title,
        description: description,
        status: status,
        startDate: start,
        dueDate: due,
        createdAt: created,
      );
}
