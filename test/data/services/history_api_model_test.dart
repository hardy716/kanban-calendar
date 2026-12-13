import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/data/services/model/history_api_model.dart';
import 'package:kanban_board/domain/models/history/task_history.dart';

void main() {
  test('문서 id는 {seriesId}_{yyyyMMdd}다 — 멱등성의 전부', () {
    expect(
      historyDocId(seriesId: 'abc', occurrenceDate: DateTime(2026, 12, 7)),
      'abc_20261207',
    );
  });

  test('한 자리 월·일은 0으로 채운다', () {
    expect(
      historyDocId(seriesId: 'x', occurrenceDate: DateTime(2027, 1, 5)),
      'x_20270105',
    );
  });

  test('시각 성분은 id에 영향을 주지 않는다', () {
    expect(
      historyDocId(seriesId: 'x', occurrenceDate: DateTime(2027, 1, 5, 23, 59)),
      'x_20270105',
    );
  });

  test('Map에서 읽어 모델이 된다', () {
    final history = historyFromData('abc_20261207', {
      'seriesId': 'abc',
      'boardId': 'b1',
      'title': '쓰레기 버리기',
      'occurrenceDate': DateTime(2026, 12, 7),
      'done': true,
    });

    expect(history.id, 'abc_20261207');
    expect(history.seriesId, 'abc');
    expect(history.boardId, 'b1');
    expect(history.title, '쓰레기 버리기');
    expect(history.occurrenceDate, DateTime(2026, 12, 7));
    expect(history.done, isTrue);
  });

  test('done이 없으면 미이행으로 읽는다', () {
    final history = historyFromData('x_20261207', {
      'seriesId': 'x',
      'boardId': 'b1',
      'title': 't',
      'occurrenceDate': DateTime(2026, 12, 7),
    });
    expect(history.done, isFalse);
  });
}
