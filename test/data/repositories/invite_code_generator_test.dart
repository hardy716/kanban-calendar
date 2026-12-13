// [generateInviteCode]의 계약을 고정한다: 8자, 혼동 문자(O·0·I·1) 없음.
//
// `Random.secure()`를 쓰는지는 이 테스트가 직접 재지 못한다(어떤 난수원을
// 썼는지는 산출물만 보고는 구별할 수 없다) — 코드 리뷰로 확인하고
// 보고서에 적는다. 여기서는 그 선택이 낳아야 하는 **결과**(알파벳 준수,
// 길이, 1000개를 뽑아도 혼동 문자가 한 번도 안 나옴)만 고정한다.

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/repositories/group/invite_repository.dart';

void main() {
  test('길이는 항상 8이다', () {
    for (var i = 0; i < 1000; i++) {
      expect(generateInviteCode().length, inviteCodeLength);
      expect(inviteCodeLength, 8);
    }
  });

  test('1000개를 뽑아도 혼동 문자(O·0·I·1)가 하나도 없다', () {
    const confusing = {'O', '0', 'I', '1'};
    for (var i = 0; i < 1000; i++) {
      final code = generateInviteCode();
      for (final char in code.split('')) {
        expect(
          confusing.contains(char),
          isFalse,
          reason: '코드 "$code"에 혼동 문자 "$char"가 있다',
        );
      }
    }
  });

  test('알파벳은 대문자+숫자뿐이다', () {
    final allowed = RegExp(r'^[A-Z0-9]+$');
    for (var i = 0; i < 1000; i++) {
      expect(allowed.hasMatch(generateInviteCode()), isTrue);
    }
  });

  test('1000개를 뽑으면 전부 다르다 — 사실상 충돌이 없다는 간접 증거', () {
    final codes = {for (var i = 0; i < 1000; i++) generateInviteCode()};
    expect(codes.length, 1000);
  });
}
