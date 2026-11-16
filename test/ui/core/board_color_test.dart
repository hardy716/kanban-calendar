import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/board/board.dart';
import 'package:kanban_board/ui/core/themes/board_color.dart';

/// task_bar.dart가 쓰던 옛 해시 팔레트를 여기 독립적으로(=실제
/// `kBoardPalette`를 참조하지 않고) 그대로 다시 적어둔다. 이 복사본이
/// "옛 화면이 실제로 보여주던 색"의 고정된 스냅샷 역할을 한다 — 실제
/// `kBoardPalette`의 순서를 누가 바꿔도 이 테스트 파일은 영향받지 않아야
/// (=RED가 떠야) 폴백이 "옛 동작과 동일"하다는 주장을 검증하는 의미가
/// 생긴다. (주입 증명 지시대로 `kBoardPalette`에서 두 항목의 순서를 바꿔
/// 다시 돌려 RED를 확인하고 되돌렸다.)
const _originalPalette = <Color>[
  Color(0xFF0969DA),
  Color(0xFF8250DF),
  Color(0xFFCF222E),
  Color(0xFF1A7F37),
  Color(0xFF9A6700),
  Color(0xFFBF3989),
  Color(0xFF057A6E),
  Color(0xFF6E40C9),
];

Color _oldBoardColor(String boardId) =>
    _originalPalette[boardId.hashCode.abs() % _originalPalette.length];

void main() {
  Board build({required String id, int? colorValue}) => Board(
        id: id,
        name: 'Sprint 1',
        ownerId: 'u1',
        createdAt: DateTime(2026, 10, 1),
        colorValue: colorValue,
      );

  group('boardColorOf', () {
    // gate 3 (CRITICAL): colorValue가 없는 보드는 옛 _boardColor 해시
    // 함수가 주던 색과 정확히 같은 색을 받아야 한다 — 이게 배포 직후(아직
    // 아무 보드도 커스텀 색을 갖기 전) 화면이 픽셀 단위로 그대로 보이는
    // 이유다.
    //
    // 주입 증명: `board_color.dart`의 `kBoardPalette`에서 두 항목(인덱스
    // 0, 1)의 순서를 바꾸고 이 테스트만 다시 돌리면 기대값(이 파일에 독립
    // 적으로 고정된 `_originalPalette` 기준)과 실제 폴백 결과가 달라져
    // RED가 뜬다. 되돌리면 다시 GREEN.
    for (final boardId in ['b1', 'board-two', 'z', 'another-board-id']) {
      test('colorValue가 없으면 옛 해시 폴백과 정확히 같은 색이다 ($boardId)', () {
        expect(boardColorOf(build(id: boardId)), _oldBoardColor(boardId));
      });
    }

    test('colorValue가 저장돼 있으면 폴백 대신 그 값을 그대로 돌려준다', () {
      const boardId = 'b1';
      const storedColorValue = 0xFF123456;

      final color = boardColorOf(
        build(id: boardId, colorValue: storedColorValue),
      );

      expect(color, const Color(storedColorValue));
      // 저장된 값이 있을 때는 해시 폴백과 달라야 의미가 있다 — 안 그러면
      // 우연히 같은 색이 나왔을 수도 있다는 의심을 못 지운다.
      expect(color, isNot(_oldBoardColor(boardId)));
    });
  });
}
