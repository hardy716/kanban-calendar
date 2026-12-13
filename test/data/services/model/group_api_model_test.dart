import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/services/model/group_api_model.dart';
import 'package:kanban_board/domain/models/group/group.dart';
import 'package:kanban_board/domain/models/group/group_member.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';

void main() {
  group('groupFromData', () {
    test('정상 문서를 그대로 읽는다', () {
      final group = groupFromData('g1', {
        'name': '우리 팀',
        'ownerId': 'u1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 1)),
        'updatedAt': Timestamp.fromDate(DateTime(2026, 12, 2)),
      });

      expect(group.id, 'g1');
      expect(group.name, '우리 팀');
      expect(group.ownerId, 'u1');
      expect(group.createdAt, DateTime(2026, 12, 1));
      expect(group.updatedAt, DateTime(2026, 12, 2));
    });

    test('updatedAt이 없으면 null이다', () {
      final group = groupFromData('g1', {
        'name': '우리 팀',
        'ownerId': 'u1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 1)),
      });

      expect(group.updatedAt, isNull);
    });

    // CRITICAL: createdAt 타입이 틀려도(Timestamp가 아닌 문자열 등) 던지지
    // 않는다 — 스트림이 문서마다 도는 자리에서 불리므로 깨진 문서 하나가
    // 그룹 목록 전체를 날리면 안 된다.
    test('createdAt 타입이 틀리면 던지지 않고 현재 시각으로 떨어진다', () {
      expect(
        () => groupFromData('g1', {
          'name': '우리 팀',
          'ownerId': 'u1',
          'createdAt': '2026-12-01',
        }),
        returnsNormally,
      );

      final group = groupFromData('g1', {
        'name': '우리 팀',
        'ownerId': 'u1',
        'createdAt': '2026-12-01',
      });
      expect(group.createdAt, isNotNull);
    });

    test('name·ownerId가 없어도 던지지 않고 빈 문자열로 떨어진다', () {
      final group = groupFromData('g1', {
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 1)),
      });

      expect(group.name, '');
      expect(group.ownerId, '');
    });
  });

  group('Group.toFirestore', () {
    test('updatedAt이 없으면 키를 유지하고 null을 보낸다', () {
      final map = Group(
        id: 'g1',
        name: '우리 팀',
        ownerId: 'u1',
        createdAt: DateTime(2026, 12, 1),
      ).toFirestore();

      expect(map.containsKey('updatedAt'), isTrue);
      expect(map['updatedAt'], isNull);
    });
  });

  group('groupMemberFromData', () {
    test('정상 문서를 그대로 읽는다', () {
      final member = groupMemberFromData('u1', {
        'uid': 'u1',
        'groupId': 'g1',
        'role': 'admin',
        'joinedAt': Timestamp.fromDate(DateTime(2026, 12, 1)),
      });

      expect(member.uid, 'u1');
      expect(member.groupId, 'g1');
      expect(member.role, GroupRole.admin);
      expect(member.joinedAt, DateTime(2026, 12, 1));
    });

    // 필수 검증: 모르는 role 문자열은 가장 낮은 권한으로 떨어진다(null로
    // 떨어뜨려 "멤버가 아님"으로 보이게 하지 않는다 — 분명히 멤버인 사람이
    // 화면에서 통째로 사라지는 쪽이 더 혼란스럽다).
    test('모르는 role 문자열은 viewer로 떨어진다', () {
      final member = groupMemberFromData('u1', {
        'uid': 'u1',
        'groupId': 'g1',
        'role': 'Admin', // 대소문자 오타 — 유효하지 않다
        'joinedAt': Timestamp.fromDate(DateTime(2026, 12, 1)),
      });

      expect(member.role, GroupRole.viewer);
    });

    test('role이 아예 없어도 viewer로 떨어진다', () {
      final member = groupMemberFromData('u1', {
        'uid': 'u1',
        'groupId': 'g1',
        'joinedAt': Timestamp.fromDate(DateTime(2026, 12, 1)),
      });

      expect(member.role, GroupRole.viewer);
    });

    test('role이 문자열이 아니어도 viewer로 떨어진다', () {
      final member = groupMemberFromData('u1', {
        'uid': 'u1',
        'groupId': 'g1',
        'role': 42,
        'joinedAt': Timestamp.fromDate(DateTime(2026, 12, 1)),
      });

      expect(member.role, GroupRole.viewer);
    });

    // uid 필드가 없으면 문서 id(곧 uid)로 보정한다 — 둘이 다를 이유가 없다.
    test('uid 필드가 없으면 문서 id로 보정한다', () {
      final member = groupMemberFromData('u1', {
        'groupId': 'g1',
        'role': 'editor',
        'joinedAt': Timestamp.fromDate(DateTime(2026, 12, 1)),
      });

      expect(member.uid, 'u1');
    });

    test('groupId가 없어도 던지지 않고 빈 문자열로 떨어진다', () {
      final member = groupMemberFromData('u1', {
        'uid': 'u1',
        'role': 'editor',
        'joinedAt': Timestamp.fromDate(DateTime(2026, 12, 1)),
      });

      expect(member.groupId, '');
    });

    // joinedAt이 없거나 타입이 틀리면 1970년으로 떨어진다(historyFromData의
    // occurrenceDate와 같은 규율 — "지금"으로 숨기면 잘못된 값이 눈에
    // 띄지 않는다).
    test('joinedAt이 없으면 1970년으로 떨어진다', () {
      final member = groupMemberFromData('u1', {
        'uid': 'u1',
        'groupId': 'g1',
        'role': 'editor',
      });

      expect(member.joinedAt, DateTime(1970));
    });

    test('joinedAt 타입이 틀려도 던지지 않고 1970년으로 떨어진다', () {
      expect(
        () => groupMemberFromData('u1', {
          'uid': 'u1',
          'groupId': 'g1',
          'role': 'editor',
          'joinedAt': 'not a timestamp',
        }),
        returnsNormally,
      );

      final member = groupMemberFromData('u1', {
        'uid': 'u1',
        'groupId': 'g1',
        'role': 'editor',
        'joinedAt': 'not a timestamp',
      });
      expect(member.joinedAt, DateTime(1970));
    });
  });

  group('GroupMember.toFirestore', () {
    test('role은 Enum.name으로 나간다', () {
      final map = GroupMember(
        uid: 'u1',
        groupId: 'g1',
        role: GroupRole.editor,
        joinedAt: DateTime(2026, 12, 1),
      ).toFirestore();

      expect(map['role'], 'editor');
    });
  });
}
