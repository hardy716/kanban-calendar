import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/services/model/invite_api_model.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';
import 'package:kanban_board/domain/models/group/invite_code.dart';

void main() {
  group('inviteCodeFromData', () {
    test('정상 문서를 그대로 읽는다', () {
      final invite = inviteCodeFromData('CODE1', {
        'groupId': 'g1',
        'role': 'editor',
        'createdBy': 'u1',
        'expiresAt': Timestamp.fromDate(DateTime(2026, 12, 20)),
        'maxUses': 5,
        'useCount': 1,
        'revoked': false,
      });

      expect(invite.code, 'CODE1');
      expect(invite.groupId, 'g1');
      expect(invite.role, GroupRole.editor);
      expect(invite.createdBy, 'u1');
      expect(invite.expiresAt, DateTime(2026, 12, 20));
      expect(invite.maxUses, 5);
      expect(invite.useCount, 1);
      expect(invite.revoked, isFalse);
    });

    // 필수 검증: 모르는 role, 누락된 uid 대응(여기서는 groupId·createdBy),
    // 타입이 틀린 createdAt(여기서는 expiresAt) — 전부 던지지 않아야 한다.
    test('모르는 role 문자열은 viewer로 떨어진다 — groupMemberFromData와 같은 규율', () {
      final invite = inviteCodeFromData('CODE1', {
        'groupId': 'g1',
        'role': 'Admin', // 오타 — 유효하지 않다
        'createdBy': 'u1',
        'expiresAt': Timestamp.fromDate(DateTime(2026, 12, 20)),
        'maxUses': 5,
        'useCount': 0,
        'revoked': false,
      });

      expect(invite.role, GroupRole.viewer);
    });

    test('groupId·createdBy가 없어도 던지지 않고 빈 문자열로 떨어진다', () {
      final invite = inviteCodeFromData('CODE1', {
        'role': 'editor',
        'expiresAt': Timestamp.fromDate(DateTime(2026, 12, 20)),
        'maxUses': 5,
        'useCount': 0,
        'revoked': false,
      });

      expect(invite.groupId, '');
      expect(invite.createdBy, '');
    });

    // 초대장은 그룹에 들어가는 열쇠다 — 애매한 문서는 "쓸 수 없는 쪽"으로
    // 떨어진다. 다른 *_api_model.dart와 기본값의 방향이 반대다.
    test('revoked가 없으면 true(폐기됨)로 떨어진다', () {
      final invite = inviteCodeFromData('CODE1', {
        'groupId': 'g1',
        'role': 'editor',
        'createdBy': 'u1',
        'expiresAt': Timestamp.fromDate(DateTime(2026, 12, 20)),
        'maxUses': 5,
        'useCount': 0,
      });

      expect(invite.revoked, isTrue);
    });

    test('expiresAt이 없거나 타입이 틀리면 1970년(이미 만료)으로 떨어진다', () {
      expect(
        () => inviteCodeFromData('CODE1', {
          'groupId': 'g1',
          'role': 'editor',
          'createdBy': 'u1',
          'expiresAt': 'not a timestamp',
          'maxUses': 5,
          'useCount': 0,
          'revoked': false,
        }),
        returnsNormally,
      );

      final invite = inviteCodeFromData('CODE1', {
        'groupId': 'g1',
        'role': 'editor',
        'createdBy': 'u1',
        'maxUses': 5,
        'useCount': 0,
        'revoked': false,
      });
      expect(invite.expiresAt, DateTime(1970));
    });

    test('maxUses가 없으면 0으로 떨어진다 — useCount < maxUses가 늘 거짓이라 쓸 수 없다', () {
      final invite = inviteCodeFromData('CODE1', {
        'groupId': 'g1',
        'role': 'editor',
        'createdBy': 'u1',
        'expiresAt': Timestamp.fromDate(DateTime(2026, 12, 20)),
        'useCount': 0,
        'revoked': false,
      });

      expect(invite.maxUses, 0);
    });

    test('code 필드가 없으면 문서 id로 보정한다', () {
      final invite = inviteCodeFromData('CODE1', {
        'groupId': 'g1',
        'role': 'editor',
        'createdBy': 'u1',
        'expiresAt': Timestamp.fromDate(DateTime(2026, 12, 20)),
        'maxUses': 5,
        'useCount': 0,
        'revoked': false,
      });

      expect(invite.code, 'CODE1');
    });
  });

  group('InviteCode.toFirestore', () {
    test('role은 Enum.name으로 나가고 code는 담지 않는다', () {
      final map = InviteCode(
        code: 'CODE1',
        groupId: 'g1',
        role: GroupRole.editor,
        createdBy: 'u1',
        expiresAt: DateTime(2026, 12, 20),
        maxUses: 5,
        useCount: 0,
        revoked: false,
      ).toFirestore();

      expect(map['role'], 'editor');
      // 문서 id가 이미 코드다 — 중복으로 저장하지 않는다(이 계획의
      // 데이터 모양 표에도 없다).
      expect(map.containsKey('code'), isFalse);
      expect(map['groupId'], 'g1');
      expect(map['createdBy'], 'u1');
      expect(map['maxUses'], 5);
      expect(map['useCount'], 0);
      expect(map['revoked'], isFalse);
    });
  });
}
