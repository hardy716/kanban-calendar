import 'package:flutter/material.dart';

import '../themes/colors.gen.dart';

/// 날짜 관련 UI(필터 바 버튼, 범위/단일 날짜 선택기)에 공통으로 쓰는 노란색
/// 계열 강조색.
///
/// [ColorScheme.primary](`#238636` 초록)를 바꾸면 앱 전체의 버튼, 포커스
/// 테두리, 칸반 컬럼의 드래그 하이라이트까지 함께 바뀐다. 그래서 전역
/// 테마가 아니라 날짜 선택기들에만 이 강조색을 덧씌운다 — 범위 선택기와
/// 태스크 다이얼로그의 단일 날짜 선택기 모두 대상이다.
///
/// [ColorName.yellow700](`#FBC02D`)는 선택 영역을 칠하는 **배경(fill)**으로는
/// 이미 쓰이고 있고 그 자리에서는 문제가 없다 — 그 위에 검은 글자를
/// 얹으니까. 하지만 **글자색(foreground)**으로 쓰면 흰 배경 대비가 약
/// 1.9:1이라 WCAG AA(4.5:1)에 한참 못 미친다. 그래서 글자/테두리에는 이
/// 모듈이 더 어두운 호박색(amber) 쌍을 쓴다 — GitHub의 "attention" 색으로,
/// 이 앱이 이미 초록 "success" 쌍을 쓰는 것과 짝을 이룬다:
///
/// - 라이트: `attention` `#9A6700`, 흰 배경(`#FFFFFF`) 대비 약 **4.84:1**
/// - 다크: `attentionEmphasis` `#BB8009`, 다크 서피스(`#161B22`) 대비 약
///   **5.10:1**
///
/// 둘 다 본문 텍스트 기준 WCAG AA(4.5:1)를 통과한다.
Color dateAccent(ColorScheme scheme) {
  return scheme.brightness == Brightness.dark
      ? ColorName.attentionEmphasis
      : ColorName.attention;
}

/// 날짜 선택기(범위/단일) 공통 테마.
///
/// 아래를 모두 강조색으로 덮는다:
/// - 범위 선택 하이라이트(기존에 이미 동작하던 부분 — 그대로 유지)
/// - 오늘 날짜 표시(선택 전엔 글자/테두리가 강조색, 선택되면 `yellow700` 위에
///   검은 글자)
/// - Cancel/OK 버튼 글자색
///
/// 입력 모드("Start Date"/"End Date" 또는 단일 날짜) 텍스트 필드는 이 함수가
/// 아니라 [dateAccentInputDecorationTheme]가 맡는다 — 이유는 그 함수의
/// 문서를 보라.
DatePickerThemeData dateAccentPickerTheme(ColorScheme scheme) {
  final accent = dateAccent(scheme);
  const endpoint = ColorName.yellow700;

  // 끝점에는 날짜 숫자가 얹히므로 진한 노랑에 검은 글자를 쓴다.
  // 사이 구간은 다크 테마에서 밝은 노랑을 깔면 그 위의 기본 밝은 글자가
  // 안 읽히므로, 알파를 낮춰 어두운 배경에 비치게 한다.
  final band = scheme.brightness == Brightness.dark
      ? endpoint.withValues(alpha: 0.28)
      : ColorName.yellow100;

  return DatePickerThemeData(
    // --- 범위 선택 하이라이트 ---
    rangeSelectionBackgroundColor: band,
    rangeSelectionOverlayColor:
        WidgetStatePropertyAll(endpoint.withValues(alpha: 0.12)),
    dayBackgroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected) ? endpoint : null,
    ),
    dayForegroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected) ? Colors.black : null,
    ),
    dayOverlayColor: WidgetStatePropertyAll(endpoint.withValues(alpha: 0.12)),

    // --- 오늘 날짜 ---
    // 선택되지 않은 오늘은 강조색 글자/테두리. 선택된 오늘은 yellow700 위에
    // 얹히므로 검은 글자를 써야 읽힌다(위 dayForegroundColor와 같은 규칙).
    todayForegroundColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.selected) ? Colors.black : accent,
    ),
    todayBorder: BorderSide(color: accent),

    // --- Cancel/OK 버튼 ---
    // DatePickerThemeData에 실제로 존재함을 Flutter SDK에서 확인했다
    // (packages/flutter/lib/src/material/date_picker_theme.dart:85-86,
    // 435, 438 — `cancelButtonStyle`/`confirmButtonStyle` 필드).
    cancelButtonStyle: TextButton.styleFrom(foregroundColor: accent),
    confirmButtonStyle: TextButton.styleFrom(foregroundColor: accent),
  );
}

/// 입력 모드(Start/End Date, 또는 단일 날짜) 텍스트 필드의 포커스 테두리와
/// 포커스된 라벨에 강조색을 입힌다.
///
/// **왜 `DatePickerThemeData.inputDecorationTheme`가 아니라 앱 전역
/// `InputDecorationTheme.of(context)`를 고쳐 쓰는가:**
/// `InputDatePickerFormField`(Flutter SDK
/// `input_decorator.dart`의 `InputDecorationThemeData.merge`,
/// `input_date_picker_form_field.dart`의 `build()`)는
/// `InputDecorationTheme.of(context).merge(datePickerTheme.inputDecorationTheme)`
/// 순서로 병합하는데, `merge`의 각 필드는 `thisValue ?? otherValue`다 —
/// 즉 **먼저 받는 쪽(앱 전역 테마)이 non-null이면 그 값이 이긴다.**
/// 이 앱의 `ui/core/themes/theme.dart`는 `focusedBorder`를 이미 초록으로 지정해 뒀으므로,
/// `DatePickerThemeData.inputDecorationTheme.focusedBorder`에 강조색을
/// 넣어도 조용히 무시된다. 그래서 전역 파일(`ui/core/themes/theme.dart`)은 건드리지
/// 않고, 피커를 감싸는 로컬 `Theme`의 `inputDecorationTheme` 자체를 이
/// 함수의 결과로 바꿔서 그 지점에서만 포커스 테두리/라벨을 덮는다 — 날짜
/// 선택기 바깥의 입력 필드는 영향받지 않는다.
InputDecorationThemeData dateAccentInputDecorationTheme(
  ThemeData ambientTheme,
  ColorScheme scheme,
) {
  final accent = dateAccent(scheme);
  return ambientTheme.inputDecorationTheme.copyWith(
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: BorderSide(color: accent, width: 2),
    ),
    floatingLabelStyle: WidgetStateTextStyle.resolveWith(
      (states) => TextStyle(
        color: states.contains(WidgetState.focused) ? accent : null,
      ),
    ),
  );
}

/// 두 색 사이의 WCAG 상대 명도 기반 대비 비율.
///
/// [Color.computeLuminance]가 WCAG 상대 명도 공식 그대로임을 Flutter SDK에서
/// 확인했다(`bin/cache/pkg/sky_engine/lib/ui/painting.dart`의
/// `computeLuminance()` — `0.2126*R + 0.7152*G + 0.0722*B`, R/G/B는 감마
/// 보정된 선형값).
double _contrastRatio(Color a, Color b) {
  final lumA = a.computeLuminance();
  final lumB = b.computeLuminance();
  final lighter = lumA > lumB ? lumA : lumB;
  final darker = lumA > lumB ? lumB : lumA;
  return (lighter + 0.05) / (darker + 0.05);
}

/// [accent]를 배경(fill)으로 썼을 때 그 위에 얹을 글자색 — 흰색/검은색 중
/// 대비가 더 높은 쪽을 고른다.
///
/// 고정값 하나를 쓸 수 없다: 라이트의 `attention`(`#9A6700`)과 다크의
/// `attentionEmphasis`(`#BB8009`)는 밝기가 뒤바뀌어 있다(다크 쪽이 더 밝은
/// 호박색이다). 실제로 계산해 보면:
/// - 라이트(`#9A6700`): 흰색 글자 **4.87:1**(통과) / 검은색 글자 4.32:1(불통과)
/// - 다크(`#BB8009`): 검은색 글자 **6.20:1**(통과) / 흰색 글자 3.39:1(불통과)
///
/// 즉 다크 쪽은 흰 글자를 쓰면 WCAG AA(4.5:1)에 못 미친다. 그래서 매번
/// [accent]를 보고 더 나은 쪽을 고른다.
Color _onDateAccent(Color accent) {
  final whiteContrast = _contrastRatio(Colors.white, accent);
  final blackContrast = _contrastRatio(Colors.black, accent);
  return whiteContrast >= blackContrast ? Colors.white : Colors.black;
}

/// 날짜 선택기(범위/단일)를 감싸는 로컬 [Theme]를 만든다.
///
/// [dateAccentPickerTheme]와 [dateAccentInputDecorationTheme]를 함께
/// 적용한다 — 입력 모드 포커스 테두리는 전역 테마가 아니라 이 로컬 Theme의
/// `inputDecorationTheme`를 통해서만 먹히기 때문에 둘을 분리하면 안 된다.
///
/// **`colorScheme.primary`까지 로컬로 덮어쓰는 이유:**
/// `DatePickerThemeData`에 필드를 넣는 것만으로는 부족한 지점이 두 군데 있다
/// — 범위 선택기(`showDateRangePicker`)의 내부 위젯 일부가 테마 필드를 거치지
/// 않고 `Theme.of(context).colorScheme.primary`를 직접 읽기 때문이다. Flutter
/// SDK(`packages/flutter/lib/src/material/date_picker.dart`)에서 확인:
///
/// 1. 캘린더 모드의 "오늘" 표시 — `_DayItemState.build()`의
///    `else if (widget.isToday)` 분기(2927~2934줄)는
///    `itemStyle = itemStyle?.apply(color: colorScheme.primary)`와
///    `border: Border.all(color: colorScheme.primary)`를 직접 쓴다.
///    `todayForegroundColor`/`todayBorder`를 읽는 다른 분기(`resolve()`,
///    2881~2888줄)와 달리 이 분기는 `DatePickerThemeData`를 전혀 참조하지
///    않는다. (대조: 단일 날짜 선택기의 `calendar_date_picker.dart`
///    `_DayState`는 1198~1221줄에서 `todayForegroundColor`/`todayBorder`를
///    제대로 읽는다 — 그래서 단일 날짜 쪽은 이미 정상이었다.)
/// 2. 입력 모드(키보드 아이콘 탭 후)의 Cancel/OK 버튼 —
///    `_InputDateRangePickerDialog.build()`의 `actions`(3142~3155줄)는
///    `style:`를 전혀 주지 않는 평범한 `TextButton`을 만든다. (대조: 단일
///    날짜 다이얼로그의 `_DatePickerDialogState`는 610/620줄에서
///    `style: datePickerTheme.cancelButtonStyle ?? defaults.cancelButtonStyle`를
///    명시적으로 쓴다.) 스타일이 없는 `TextButton`의 기본 글자색은
///    `text_button.dart`의 `_TextButtonDefaultsM3.foregroundColor`
///    (513~519줄)가 `colorScheme.primary`로 정의한다 — 그래서 초록으로
///    보인다.
///
/// 두 경우 모두 결국 `colorScheme.primary`로 수렴하므로, 개별 필드를 쫓는
/// 대신 이 로컬 `Theme`의 `colorScheme.primary` 자체를 강조색으로 바꾼다.
/// `Theme`가 피커 다이얼로그만 감싸므로 앱 전역 초록(`ui/core/themes/theme.dart`,
/// `kanban_column.dart`의 드래그 하이라이트 등)은 그대로 유지된다.
///
/// **선택된 날의 노란 배경(`yellow700`)이 깨지지 않는 이유:** 위 2881~2888줄
/// (범위)과 1198~1221줄(단일)의 `resolve()`/`effectiveValue()`는
/// `datePickerTheme.<field>?.resolve(states)`가 해당 상태에서 non-null이면
/// 그 값을 그대로 쓰고, defaults(=`colorScheme`에서 파생)는 그 결과가
/// null일 때만 본다. [dateAccentPickerTheme]의 `dayBackgroundColor`/
/// `dayForegroundColor`는 `WidgetState.selected`에 대해 항상 non-null
/// (`yellow700`/검은색)을 반환하므로, `colorScheme.primary`를 바꿔도 선택된
/// 날의 배경/글자색은 defaults를 거치지 않고 그대로 유지된다.
Widget wrapWithDateAccentTheme(BuildContext context, Widget child) {
  final ambientTheme = Theme.of(context);
  final scheme = ambientTheme.colorScheme;
  final accent = dateAccent(scheme);
  return Theme(
    data: ambientTheme.copyWith(
      datePickerTheme: dateAccentPickerTheme(scheme),
      inputDecorationTheme: dateAccentInputDecorationTheme(ambientTheme, scheme),
      colorScheme: scheme.copyWith(
        primary: accent,
        onPrimary: _onDateAccent(accent),
      ),
    ),
    child: child,
  );
}

/// 필터 바의 "Date range" 버튼에 쓰는 강조색 스타일 — 아이콘/글자와 테두리를
/// 강조색으로 물들인다.
ButtonStyle dateAccentButtonStyle(ColorScheme scheme) {
  final accent = dateAccent(scheme);
  return OutlinedButton.styleFrom(
    foregroundColor: accent,
    side: BorderSide(color: accent),
  );
}
