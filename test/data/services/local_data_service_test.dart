// 번들의 JSON을 도메인 모델로 옮기는 Service.
//
// **진짜 asset 파일을 읽는다.** 가짜 JSON만 검사하면 파싱 코드는 맞는데
// `assets/demo/*.json`이 깨져 있는 상태를 못 본다 — 데모가 빈 화면으로 뜨는
// 가장 흔한 경로가 그것이다. `rootBundle`은 pubspec에 등록된 asset을
// 테스트에서도 읽어 준다.

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/config/assets.dart';
import 'package:kanban_board/data/services/local/local_data_service.dart';
import 'package:kanban_board/domain/models/task/task_status.dart';

const _owner = 'demo-user';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final service = LocalDataService(ownerId: _owner);
  final at = DateTime(2026, 11, 17, 10, 30);

  group('진짜 asset 파일', () {
    test('boards.json이 읽히고 소유자가 박힌다', () async {
      final boards = await service.getBoards(now: at);

      expect(boards, isNotEmpty);
      expect(boards.every((b) => b.ownerId == _owner), isTrue);
      expect(boards.every((b) => b.name.isNotEmpty), isTrue);
      // id가 겹치면 수정·삭제가 엉뚱한 보드를 건드린다.
      expect(boards.map((b) => b.id).toSet().length, boards.length);
    });

    test('tasks.json이 읽히고 다섯 상태를 모두 채운다', () async {
      // 칸반이 비어 보이지 않으려면 상태가 고루 있어야 한다.
      final tasks = await service.getTasks(now: at);

      expect(tasks.map((t) => t.status).toSet(), TaskStatus.values.toSet());
      expect(tasks.map((t) => t.id).toSet().length, tasks.length);
    });

    test('모든 태스크가 실제 보드를 가리킨다', () async {
      // 고아 태스크는 칸반에서 보이지 않으면서 달력에만 뜬다.
      final boardIds = (await service.getBoards(now: at)).map((b) => b.id).toSet();
      final tasks = await service.getTasks(now: at);

      for (final task in tasks) {
        expect(boardIds, contains(task.boardId), reason: task.id);
      }
    });

    test('날짜 없는 태스크가 있다 — 달력의 미배치 시트용이다', () async {
      final tasks = await service.getTasks(now: at);
      expect(
        tasks.where((t) => t.startDate == null && t.dueDate == null),
        isNotEmpty,
      );
    });

    test('색은 16진 문자열로 적히고 ARGB로 파싱된다', () async {
      final boards = await service.getBoards(now: at);
      final colored = boards.where((b) => b.colorValue != null);

      expect(colored, isNotEmpty);
      // 알파 채널이 빠지면 투명한 보드가 된다.
      expect(colored.every((b) => (b.colorValue! >> 24) == 0xFF), isTrue);
    });
  });

  group('날짜는 절대값이 아니라 오프셋이다', () {
    // 고정 날짜를 박으면 몇 달 뒤 달력이 과거만 가득한 채로 열린다.
    test('기준 시각을 바꾸면 결과 날짜도 따라 움직인다', () async {
      final a = await service.getTasks(now: DateTime(2026, 1, 10));
      final b = await service.getTasks(now: DateTime(2027, 6, 20));

      final withDue = a.indexWhere((t) => t.dueDate != null);
      expect(withDue, isNot(-1));
      expect(a[withDue].dueDate!.year, 2026);
      expect(b[withDue].dueDate!.year, 2027);
    });

    test('오프셋 0은 오늘 자정이다', () async {
      final tasks = await service.getTasks(now: at);
      final dated = tasks.firstWhere((t) => t.dueDate != null);

      expect(dated.dueDate!.hour, 0);
      expect(dated.dueDate!.minute, 0);
    });
  });

  group('asset 로더를 끼울 수 있다', () {
    test('번들 없이도 파싱을 검사할 수 있다', () async {
      final fake = LocalDataService(
        ownerId: 'o1',
        loadAsset: (key) async => key == Assets.demoBoards
            ? jsonEncode([
                {'id': 'b1', 'name': '테스트', 'createdDaysAgo': 1}
              ])
            : '[]',
      );

      final boards = await fake.getBoards(now: at);
      expect(boards.single.name, '테스트');
      // colorValue가 없으면 null — 해시 폴백으로 돌아간다.
      expect(boards.single.colorValue, isNull);
    });

    test('읽을 수 없는 asset은 그대로 던진다 — 조용히 비우지 않는다', () async {
      final broken = LocalDataService(
        ownerId: 'o1',
        loadAsset: (_) async => throw PlatformException(code: 'missing'),
      );

      // 빈 목록으로 삼키면 데모가 "보드 없음"으로 뜨고 원인을 알 수 없다.
      await expectLater(broken.getBoards(), throwsA(isA<PlatformException>()));
    });
  });
}
