// 화면에 뜨는 글자가 ARB를 거치지 않고 위젯에 박혀 있는지 본다.
//
// 걱정의 출처: `localization_test.dart`는 **ARB에 들어온 키**가 두 언어로
// 다 번역됐는지를 본다. 애초에 ARB에 들어오지 못한 문구는 그 그물에 걸리지
// 않는다 — `task_card.dart`의 `Text('more...')`가 정확히 그랬다. 카드 설명이
// 두 줄을 넘으면 한국어 화면에도 영어로 떴는데, 136개 키가 전부 초록이었다.
//
// 그래서 반대 방향으로 한 번 더 묻는다: 소스에 **텍스트 자리의 문자열
// 리터럴**이 남아 있는가.
//
// 보간만 있는 리터럴(`'${day.day}'`)은 번역할 것이 없으므로 제외한다.
// 숫자·기호만 있는 것도 마찬가지다.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 사용자에게 글자를 그리는 자리들. 여기 문자열 리터럴이 오면 번역을
/// 건너뛴 것이다.
final _textSlot = RegExp(
  r"""(?:\bText\s*\(|\b(?:labelText|hintText|tooltip|helperText|errorText|semanticsLabel)\s*:)\s*(?:const\s+)?(['"])((?:\\.|(?!\1)[^\\])*)\1""",
);

/// 보간 조각을 걷어낸 뒤에도 글자가 남는가. `'${a.b}'`는 여기서 걸러진다.
bool _needsTranslation(String literal) {
  final withoutInterpolation =
      literal.replaceAll(RegExp(r'\$\{[^}]*\}|\$\w+'), '');
  return RegExp(r'[A-Za-z가-힣]').hasMatch(withoutInterpolation);
}

/// 줄 주석을 지운다. 따옴표 안의 `//`는 건드리지 않는다 — URL 하나 때문에
/// 그 줄 전체가 사라지면 스캐너가 조용히 눈을 감는다.
String _stripLineComments(String source) {
  final out = StringBuffer();
  for (final line in source.split('\n')) {
    var quote = '';
    var cut = line.length;
    for (var i = 0; i < line.length; i++) {
      final c = line[i];
      if (quote.isNotEmpty) {
        if (c == r'\') {
          i++;
        } else if (c == quote) {
          quote = '';
        }
        continue;
      }
      if (c == "'" || c == '"') {
        quote = c;
        continue;
      }
      if (c == '/' && i + 1 < line.length && line[i + 1] == '/') {
        cut = i;
        break;
      }
    }
    out.writeln(line.substring(0, cut));
  }
  return out.toString();
}

/// [source]에서 번역을 거치지 않은 문구를 모은다. 줄 번호는 1부터다.
List<(int, String)> findHardcodedStrings(String source) {
  final stripped = _stripLineComments(source);
  final found = <(int, String)>[];

  for (final match in _textSlot.allMatches(stripped)) {
    final literal = match.group(2)!;
    if (!_needsTranslation(literal)) continue;
    final line = '\n'.allMatches(stripped.substring(0, match.start)).length + 1;
    found.add((line, literal));
  }
  return found;
}

/// 번역하지 않는 것이 **맞는** 자리. 늘릴 때는 이유를 함께 적는다.
const _allowed = {
  // 언어 전환 버튼은 바뀔 언어를 그 언어의 글자로 적는다. 'EN'을 한국어로
  // 옮기면 영어를 모르는 사람이 아니라 **영어 사용자**가 길을 잃는다.
  'lib/ui/settings/widgets/locale_toggle_button.dart',
};

void main() {
  test('검출기가 박힌 문구를 실제로 잡는다', () {
    // 비공허성. 아래 '구멍이 없다'가 통과하는 이유가 "스캐너가 아무것도
    // 보지 못해서"일 수 있다 — 정규식 한 글자만 틀어져도 그렇게 된다.
    const sample = '''
      Text('Hello'),
      Text(l10n.greeting),
      Text('\${count}'),
      TextField(decoration: InputDecoration(labelText: 'Name')),
      // Text('이건 주석이라 세면 안 된다'),
    ''';

    expect(
      findHardcodedStrings(sample).map((e) => e.$2),
      ['Hello', 'Name'],
    );
  });

  test('lib/에 번역을 거치지 않은 문구가 없다', () {
    final offenders = <String>[];
    var scanned = 0;

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.contains('/generated/')) continue;
      if (_allowed.contains(entity.path)) continue;

      scanned++;
      for (final (line, literal) in findHardcodedStrings(
        entity.readAsStringSync(),
      )) {
        offenders.add('${entity.path}:$line  "$literal"');
      }
    }

    // 비공허성. 경로가 틀려 파일을 하나도 못 읽어도 위 루프는 조용히 통과한다.
    expect(scanned, greaterThan(50),
        reason: 'lib/를 제대로 훑지 못했다 — 스캔한 파일이 $scanned개뿐이다');

    expect(offenders, isEmpty,
        reason: 'ARB를 거치지 않고 위젯에 박힌 문구가 있다. '
            'arb/ 양쪽에 키를 넣고 AppLocalizations로 꺼내 써라:\n'
            '${offenders.join('\n')}');
  });
}
