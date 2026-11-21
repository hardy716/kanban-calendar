// 코드가 쓰는 글자 굵기가 **번들에 실제로 들어 있는지** 본다.
//
// 걱정의 출처: Flutter는 선언되지 않은 굵기를 요청받아도 **던지지 않는다.**
// 가장 가까운 벌로 조용히 그린다. 그래서 `FontWeight.w300`을 쓰면 화면은
// 그럭저럭 나오고, 디자인만 어긋난 채 아무도 모른다.
//
// 이 그물이 필요한 이유는 `pubspec.yaml`에서 굵기를 **줄였기** 때문이다.
// 아홉 벌을 전부 싣던 때는 무엇을 써도 맞았다. 지금은 400~700 네 벌뿐이고,
// 한 벌이 800KB쯤 되는 한글 폰트라 되돌릴 이유도 없다 — 대신 범위를
// 벗어나는 사용을 여기서 잡는다.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/ui/core/themes/theme.dart';

/// `pubspec.yaml`의 Pretendard 선언에서 굵기를 읽는다.
///
/// 목록을 테스트에 손으로 적지 않는다 — 적어 두면 pubspec을 고칠 때 둘이
/// 어긋나고, 그 순간 이 테스트는 사실이 아닌 것을 지키게 된다.
Set<int> declaredWeights() {
  final lines = File('pubspec.yaml').readAsLinesSync();
  final start = lines.indexWhere((l) => l.trim() == '- family: Pretendard');
  expect(start, isNot(-1), reason: 'pubspec에서 Pretendard 선언을 찾지 못했다');

  final weights = <int>{};
  for (final line in lines.skip(start + 1)) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;

    // 다음 family, 또는 들여쓰기가 얕아진 줄(= 상위 키로 돌아감)에서 멈춘다.
    // `fonts:`(6칸)와 그 아래 항목들(8칸 이상)만 이 블록에 속한다.
    final indent = line.length - line.trimLeft().length;
    if (trimmed.startsWith('- family:') || indent < 6) break;

    final match = RegExp(r'^weight:\s*(\d+)$').firstMatch(trimmed);
    if (match != null) weights.add(int.parse(match.group(1)!));
  }
  return weights;
}

/// `lib/`에서 쓰는 모든 굵기. `FontWeight.bold`는 w700이다.
Set<int> usedWeights() {
  final used = <int>{};
  final pattern = RegExp(r'FontWeight\.(w[1-9]00|bold|normal)');

  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    if (entity.path.contains('/generated/')) continue;

    for (final match in pattern.allMatches(entity.readAsStringSync())) {
      used.add(switch (match.group(1)!) {
        'bold' => 700,
        'normal' => 400,
        final w => int.parse(w.substring(1)),
      });
    }
  }
  return used;
}

void main() {
  test('pubspec에서 굵기를 읽어 온다', () {
    // 비공허성. 파싱이 깨져 빈 집합을 돌려주면 아래 단정들이 전부
    // 공짜로 통과한다 — 혹은 전부 실패한다. 어느 쪽도 뜻이 없다.
    expect(declaredWeights(), isNotEmpty);
    expect(declaredWeights(), contains(400),
        reason: '본문 굵기(400)가 빠졌다 — 파싱이 깨졌거나 폰트 선언이 깨졌다');
  });

  test('코드가 쓰는 굵기를 찾아 온다', () {
    // 같은 이유의 비공허성. 스캐너가 아무것도 못 찾으면 그물이 없는 것과 같다.
    expect(usedWeights(), isNotEmpty,
        reason: 'lib/에서 FontWeight 사용을 하나도 찾지 못했다 — 스캐너가 고장났다');
  });

  test('코드가 쓰는 굵기가 모두 번들에 들어 있다', () {
    final declared = declaredWeights();
    final missing = usedWeights().where((w) => !declared.contains(w)).toList()
      ..sort();

    expect(missing, isEmpty,
        reason: '선언되지 않은 굵기를 쓰고 있다: $missing\n'
            'Flutter는 이것을 예외로 알리지 않고 가장 가까운 벌로 그린다.\n'
            'pubspec.yaml의 Pretendard 목록에 추가하거나, 선언된 굵기'
            '($declared)만 써라.');
  });

  test('테마 기본값도 번들에 들어 있다', () {
    // 코드가 직접 쓰지 않아도 Material 기본 TextTheme이 요구하는 굵기가 있다.
    // 그쪽이 빠지면 앱 전체 본문이 다른 벌로 그려진다.
    final declared = declaredWeights();
    final themeWeights = <int>{};

    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      final text = theme.textTheme;
      for (final style in [
        text.displayLarge, text.displayMedium, text.displaySmall,
        text.headlineLarge, text.headlineMedium, text.headlineSmall,
        text.titleLarge, text.titleMedium, text.titleSmall,
        text.bodyLarge, text.bodyMedium, text.bodySmall,
        text.labelLarge, text.labelMedium, text.labelSmall,
      ]) {
        themeWeights.add((style?.fontWeight ?? FontWeight.w400).value);
      }
    }

    expect(themeWeights.where((w) => !declared.contains(w)), isEmpty,
        reason: '테마가 쓰는 굵기 $themeWeights 중 선언되지 않은 것이 있다. '
            '선언된 것: $declared');
  });
}
