import 'package:flutter/material.dart';

import '../../../domain/models/auth/credential_policy.dart';
import '../../../utils/app_error.dart';
import '../localization/generated/app_localizations.dart';

/// 원인별 사용자 문구. 특정된 원인은 구체적으로, 미상은 일반 문구로.
///
/// 문구가 [AppLocalizations]에서 오므로 **로케일을 받아야 한다.** 원인은
/// 도메인이 정하고 말은 UI가 고른다는 규칙은 그대로다 — 바뀐 것은 그 말이
/// 이제 ARB에 있다는 것뿐이다.
String errorMessage(AppError error, AppLocalizations l10n) => switch (error) {
      PermissionDenied() => l10n.errorPermissionDenied,
      Unauthenticated() => l10n.errorUnauthenticated,
      EmailNotVerified() => l10n.errorEmailNotVerified,
      NetworkUnavailable() => l10n.errorNetworkUnavailable,
      NotFound() => l10n.errorNotFound,
      TooManyRequests() => l10n.errorTooManyRequests,
      Unexpected() => l10n.errorUnexpected,
    };

/// `Result`의 오류를 문구로 바꾼다. 화면이 직접 쓰는 입구다.
///
/// `Exception`을 받는 이유는 `Result.error`의 채널 타입이 그것이기 때문이다.
/// 분류는 이미 Repository가 끝냈고 여기 오는 값은 [AppError]지만, 타입이
/// 그것을 강제하지는 못하므로 [toAppError]를 한 번 통과시킨다.
String errorMessageOf(Exception error, AppLocalizations l10n) =>
    errorMessage(toAppError(error, StackTrace.current), l10n);

/// 새 비밀번호가 어긴 정책을 문구로 바꾼다.
///
/// **한 벌만 둔다.** 로그인 폼과 비밀번호 변경창이 각자 같은 매핑을 들고
/// 있었고, `missingLetter`를 `missingLowercase`로 바꿀 때 두 곳을 따로
/// 고쳐야 했다 — 한쪽을 잊으면 같은 정책이 화면마다 다르게 말한다.
String? passwordProblemMessage(PasswordProblem? problem, AppLocalizations l10n) =>
    switch (problem) {
      null => null,
      PasswordProblem.empty => l10n.pleaseEnterPassword,
      PasswordProblem.tooShort => l10n.useAtLeastChars(minPasswordLength),
      PasswordProblem.missingLowercase => l10n.includeLowercase,
      PasswordProblem.missingDigit => l10n.includeNumber,
      PasswordProblem.missingSymbol => l10n.includeSymbol,
      PasswordProblem.unsupportedSymbol => l10n.unsupportedSymbol,
    };

/// 이메일 형식 문제를 문구로 바꾼다.
String? emailProblemMessage(EmailProblem? problem, AppLocalizations l10n) =>
    switch (problem) {
      null => null,
      EmailProblem.empty => l10n.pleaseEnterEmail,
      EmailProblem.malformed => l10n.pleaseEnterValidEmail,
    };

/// 실패를 사용자에게 알린다.
///
/// 여기서는 로그를 남기지 않는다. 원본 예외와 연산 이름은 Repository의 catch
/// 블록이 이미 남겼다.
void showAppError(BuildContext context, Exception error) => showAppErrorOn(
      ScaffoldMessenger.of(context),
      error,
      AppLocalizations.of(context),
    );

/// `BuildContext`가 await를 건너 살아남지 못하는 자리에서 쓴다.
///
/// 다이얼로그를 먼저 닫고 비동기 작업을 하는 경우가 그렇다. 문구도 미리
/// 뽑아 두어야 한다 — `AppLocalizations.of(context)`는 context를 필요로 한다.
void showAppErrorOn(
  ScaffoldMessengerState messenger,
  Exception error,
  AppLocalizations l10n,
) {
  messenger.showSnackBar(SnackBar(content: Text(errorMessageOf(error, l10n))));
}
