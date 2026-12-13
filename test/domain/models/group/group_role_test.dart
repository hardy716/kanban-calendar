import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/group/group_role.dart';

void main() {
  group('isAtLeast', () {
    test('admin은 viewer 이상이다', () {
      expect(GroupRole.admin.isAtLeast(GroupRole.viewer), isTrue);
    });

    test('viewer는 admin 이상이 아니다', () {
      expect(GroupRole.viewer.isAtLeast(GroupRole.admin), isFalse);
    });

    test('같은 역할은 서로 이상이다', () {
      expect(GroupRole.editor.isAtLeast(GroupRole.editor), isTrue);
    });
  });

  // firestore.rules의 roleRank와 **순서가 일치**해야 한다. 규칙은
  // admin 3 / editor 2 / viewer 1 / 그 외 0이다(`firestore.rules`의
  // `function roleRank(r)` 참고). 이 숫자가 Dart 쪽과 어긋나면 클라이언트가
  // 보여주는 권한과 서버가 실제로 허용하는 권한이 갈린다.
  test('rank가 firestore.rules의 roleRank와 같은 숫자다', () {
    expect(GroupRole.admin.rank, 3);
    expect(GroupRole.editor.rank, 2);
    expect(GroupRole.viewer.rank, 1);
  });

  test('rank 순서가 viewer < editor < admin이다', () {
    expect(GroupRole.viewer.rank, lessThan(GroupRole.editor.rank));
    expect(GroupRole.editor.rank, lessThan(GroupRole.admin.rank));
  });

  group('byName', () {
    test('이름으로 왕복한다', () {
      for (final role in GroupRole.values) {
        expect(GroupRole.values.byName(role.name), role);
      }
    });

    // `GroupRole.values.byName`은 Dart core의 동작이다 — 모르는 이름을 주면
    // ArgumentError를 던진다. 역직렬화(`group_api_model.dart`)는 이 호출을
    // 직접 쓰지 않고 가드로 감싸 모르는 값을 가장 낮은 권한(viewer)으로
    // 떨어뜨린다 — 그 가드가 막아야 할 지점이 바로 여기다.
    test('모르는 이름은 ArgumentError를 던진다 — 역직렬화가 막아야 하는 지점', () {
      expect(() => GroupRole.values.byName('Admin'), throwsArgumentError);
      expect(() => GroupRole.values.byName('owner'), throwsArgumentError);
    });
  });
}
