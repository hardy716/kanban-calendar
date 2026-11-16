import 'package:flutter/material.dart';

import '../../../domain/models/board/board.dart';

/// 보드별 고정 팔레트. `task_bar.dart`에서 그대로 옮겨왔다 — Board에
/// `colorValue`가 없던 시절, 보드 색을 id 해시로 대체하던 유일한 자리였다.
const List<Color> kBoardPalette = <Color>[
  Color(0xFF0969DA),
  Color(0xFF8250DF),
  Color(0xFFCF222E),
  Color(0xFF1A7F37),
  Color(0xFF9A6700),
  Color(0xFFBF3989),
  Color(0xFF057A6E),
  Color(0xFF6E40C9),
];

/// [boardId]만의 순수 함수로 결정론적인 보드 색을 고른다. `colorValue`가
/// 없는(과거 보드 전부, 그리고 색을 고르지 않은 새 보드) 경우의 폴백이다.
/// `task_bar.dart`의 옛 `_boardColor`를 그대로 옮겨왔다 — 같은 보드는
/// 리빌드·위젯 종류를 가리지 않고 항상 같은 색을 받아야 한다.
Color boardColorFromHash(String boardId) {
  return kBoardPalette[boardId.hashCode.abs() % kBoardPalette.length];
}

/// 보드에 저장된 `colorValue`가 있으면 그 색을, 없으면 [boardColorFromHash]
/// 폴백을 돌려준다.
///
/// 색 결정의 단일 진실이다. 보드 목록 화면은 Riverpod 없이 돌아
/// `boardColorProvider`를 읽을 수 없는데, 그렇다고 "저장된 색이 없으면
/// 해시"라는 규칙을 화면에 다시 적으면 아직 provider를 쓰는 캘린더와
/// 갈라진다. 그래서 provider도 이 함수를 거친다.
///
/// 이 파일이 `ui/core/themes/`에 있고 provider는 `features/board/`에 남은
/// 이유가 그 방향이다 — provider는 `boardListProvider`(피처 내부)를 읽어야
/// 하고, `ui/`는 피처 내부를 import할 수 없다(dependency_rule_test).
/// 순수한 쪽만 내려오면 그 선을 넘지 않는다.
Color boardColorOf(Board board) {
  final colorValue = board.colorValue;
  if (colorValue != null) {
    return Color(colorValue);
  }
  return boardColorFromHash(board.id);
}
