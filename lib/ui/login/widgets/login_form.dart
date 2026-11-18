import 'package:flutter/material.dart';

import '../../../domain/models/auth/auth_outcome.dart';
import '../../../domain/models/auth/credential_policy.dart';
import '../../core/ui/error_feedback.dart';
import '../../core/ui/status_banner.dart';
import '../../../utils/result.dart';
import '../view_models/login_viewmodel.dart';
import '../../core/localization/generated/app_localizations.dart';

/// 로그인·가입 폼.
///
/// 로딩 상태를 **들고 있지 않다** — 옛 `_isLoading`은
/// [LoginViewModel.signIn]·[LoginViewModel.signUp]의 `running`으로 옮겨갔고,
/// 그래서 submit에 try/finally가 없다.
///
/// 반면 배너 문구(`_errorMessage`)는 여전히 이 State가 들고 있다. 결과를
/// ViewModel에서 **읽어** 문구로 바꾸지만, 보관은 여기서 한다 — 라우터가
/// refresh하면 라우트 빌더가 다시 돌아 ViewModel이 새로 만들어지는데(인증
/// 상태가 바뀔 때마다 그렇다), 문구를 ViewModel에 두면 그 순간 배너가
/// 사라진다. 이 State는 같은 자리에 남으므로 살아남는다.
class LoginForm extends StatefulWidget {
  const LoginForm({super.key, required this.viewModel});

  final LoginViewModel viewModel;

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isRegisterMode = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  LoginViewModel get _viewModel => widget.viewModel;

  CredentialsArgs get _credentials => CredentialsArgs(
        email: _emailController.text,
        password: _passwordController.text,
      );

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _errorMessage = null);

    if (_isRegisterMode) {
      await _register();
    } else {
      await _login();
    }
  }

  Future<void> _login() async {
    // 결과는 try가 아니라 command.result로 읽는다 — [Command.execute]는
    // 던지지 않는 것이 계약이다.
    await _viewModel.signIn.execute(_credentials);

    if (!mounted) return;

    // 인프라 실패와 도메인 결과를 **따로** 읽는다. 자격 오류는 error가 아니라
    // `signInOutcome`으로 오고(ViewModel 머리말 참고), 그래야 비밀번호 오타와
    // 네트워크 장애가 서로 다른 문구를 받는다.
    final l10n = AppLocalizations.of(context);

    if (_viewModel.signIn.result case Error(:final error)) {
      setState(() => _errorMessage = errorMessageOf(error, l10n));
      return;
    }

    switch (_viewModel.signInOutcome) {
      case SignedIn():
        break; // 라우터가 로그인 상태를 보고 알아서 넘긴다
      case NeedsEmailVerification():
        _showVerificationDialog();
      case InvalidCredentials():
        setState(() => _errorMessage = l10n.invalidEmailOrPassword);
      case null:
        break; // 실행되지 않은 명령 — 재진입이 막힌 경우다
    }
  }

  Future<void> _register() async {
    await _viewModel.signUp.execute(_credentials);

    if (!mounted) return;

    final l10n = AppLocalizations.of(context);

    if (_viewModel.signUp.result case Error(:final error)) {
      setState(() => _errorMessage = errorMessageOf(error, l10n));
      return;
    }

    switch (_viewModel.signUpOutcome) {
      case SignedUp():
        _showVerificationDialog();
      case EmailAlreadyInUse():
        setState(() => _errorMessage = l10n.emailAlreadyRegistered);
      case InvalidEmail():
        setState(() => _errorMessage = l10n.invalidEmailFormat);
      case WeakPassword():
        setState(() => _errorMessage = l10n.passwordTooWeak);
      case null:
        break;
    }
  }

  Future<void> _reset() async {
    // 문구를 미리 뽑는다 — `AppLocalizations.of`는 context를 필요로 하고,
    // 아래 await 뒤의 context는 죽어 있을 수 있다.
    final l10n = AppLocalizations.of(context);

    // **이메일만 검증한다.** `_formKey.currentState!.validate()`를 부르면
    // 비밀번호 칸까지 빨개지는데, 이 버튼은 비밀번호를 **모르는** 사람이
    // 누른다 — 그 빨간 줄은 "비밀번호를 채워라"는 엉뚱한 지시가 된다.
    //
    // 검증 없이 보내던 때는 빈 칸으로 눌러도 서버까지 갔고, Firebase의
    // `invalid-email`이 오류 매핑에 없어 "문제가 발생했습니다."라는 일반
    // 문구가 돌아왔다. 비밀번호를 잊은 사람에게 가장 쓸모없는 답이다.
    if (validateEmail(_emailController.text) case final problem?) {
      setState(() => _errorMessage = emailProblemMessage(problem, l10n));
      return;
    }

    // 메신저를 미리 잡는다 — State 객체라 await를 건너 살아남으므로 뒤에
    // mounted 검사가 필요 없다.
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _errorMessage = null);

    await _viewModel.sendPasswordReset.execute(_emailController.text);

    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (_viewModel.sendPasswordReset.result) {
          Error(:final error) => errorMessageOf(error, l10n),
          _ => l10n.passwordResetSent,
        }),
      ),
    );
  }

  void _showVerificationDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _EmailVerificationDialog(
        viewModel: _viewModel,
        onVerified: () {
          Navigator.of(context).pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    // 두 명령을 함께 듣는다 — 로그인이든 가입이든 폼 전체가 같은 모양으로
    // 잠긴다. 옛 `_isLoading`이 하던 일이다.
    return ListenableBuilder(
      listenable: Listenable.merge([_viewModel.signIn, _viewModel.signUp]),
      builder: (context, _) {
        final isLoading =
            _viewModel.signIn.running || _viewModel.signUp.running;

        return Form(
          key: _formKey,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.view_kanban,
                  size: 80, color: theme.colorScheme.primary),
              const SizedBox(height: 24),
              Text(
                l10n.appTitle,
                style: theme.textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),
              TextFormField(
                controller: _emailController,
                decoration: InputDecoration(
                  labelText: l10n.email,
                  hintText: l10n.enterYourEmail,
                  prefixIcon: const Icon(Icons.email_outlined),
                  border:
                      OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                // 형식 검사는 로그인에도 건다 — 오타는 가입에서만 나는 것이
                // 아니고, 틀린 주소를 서버까지 보낼 이유가 없다.
                // 문구 매핑은 `error_feedback.dart`의 한 벌을 쓴다 —
                // 비밀번호 변경창과 같은 말을 해야 한다.
                validator: (value) =>
                    emailProblemMessage(validateEmail(value), l10n),
                enabled: !isLoading,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                decoration: InputDecoration(
                  labelText: l10n.password,
                  hintText: l10n.enterYourPassword,
                  prefixIcon: const Icon(Icons.lock_outlined),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword
                        ? Icons.visibility_off
                        : Icons.visibility),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                  border:
                      OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                // 정책을 **로그인에도** 건다. 약한 비밀번호가 계속 쓰이는
                // 것을 막으려면 들어오는 길목에서도 걸러야 한다.
                //
                // 대가가 있다: 정책 이전에 만들어진 비밀번호를 쓰는 사람은
                // 서버에서는 멀쩡한데 폼에서 막힌다. 그 사람이 갇히지 않도록
                // **Reset Password를 항상 띄운다**(아래) — 그것이 유일한
                // 탈출구다.
                validator: (value) =>
                    passwordProblemMessage(validateNewPassword(value), l10n),
                onFieldSubmitted: (_) => _submit(),
                enabled: !isLoading,
              ),
              // 실패는 폼 안의 배너로 말한다. SnackBar가 아닌 이유는 사용자가
              // 고쳐야 할 입력 바로 옆에 있어야 하기 때문이다 — 틀린
              // 비밀번호를 다시 치는 동안에도 문구가 떠 있어야 한다.
              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline,
                          color: theme.colorScheme.error, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onErrorContainer),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              // 오류 배너 **안이 아니라 밖**에 있다. 배너는 제출이 서버까지
              // 갔다가 실패해야 뜨는데, 폼 validator에 막히면 제출 자체가
              // 일어나지 않는다. 정책 이전의 비밀번호를 쓰는 사람이 정확히
              // 그 상태에 빠지므로, 배너 안에 두면 탈출구가 보이지 않는다.
              if (!_isRegisterMode)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: isLoading ? null : _reset,
                    style: TextButton.styleFrom(
                      textStyle: theme.textTheme.bodyMedium,
                    ),
                    child: Text(l10n.resetPassword),
                  ),
                ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: isLoading ? null : _submit,
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16)),
                child: isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_isRegisterMode ? l10n.createAccount : l10n.login),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: isLoading
                    ? null
                    : () {
                        setState(() {
                          _isRegisterMode = !_isRegisterMode;
                          _errorMessage = null;
                        });
                      },
                child: Text(_isRegisterMode
                    ? l10n.alreadyHaveAccount
                    : l10n.dontHaveAccount),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 인증 대기 다이얼로그. 재전송과 "확인했다"를 띄운다.
///
/// StatefulWidget인 이유는 둘이다. 하나는 [State.mounted] — 두 동작 모두
/// await를 건너 다이얼로그를 pop하거나 문구를 띄우는데, 그 사이에 라우터가
/// 이 다이얼로그를 걷어낼 수 있다. 다른 하나는 [_status]다.
/// 옛 `_isChecking`·`_isResending`은 명령의 `running`으로 옮겨갔다.
class _EmailVerificationDialog extends StatefulWidget {
  const _EmailVerificationDialog({
    required this.viewModel,
    required this.onVerified,
  });

  final LoginViewModel viewModel;
  final VoidCallback onVerified;

  @override
  State<_EmailVerificationDialog> createState() =>
      _EmailVerificationDialogState();
}

class _EmailVerificationDialogState extends State<_EmailVerificationDialog> {
  LoginViewModel get _viewModel => widget.viewModel;

  /// 두 버튼이 한 답. 다이얼로그 **안에서** 말한다.
  ///
  /// 예전에는 SnackBar였다. 보이기는 했지만 제자리가 아니었다 — 다이얼로그는
  /// 화면 가운데인데 SnackBar는 창 맨 아래 가장자리에 떠서, 1280x773 데스크톱
  /// 창에서 누른 버튼과 400픽셀 넘게 벌어진다. 게다가 SnackBar는 모달 배리어
  /// **아래**에 그려져 흐려진 회색으로 나온다. 이 파일의 로그인 폼이 실패를
  /// SnackBar가 아니라 폼 안의 배너로 말하는 것과 같은 이유다.
  ({String text, bool isError})? _status;

  Future<void> _checkVerification() async {
    setState(() => _status = null);

    await _viewModel.checkEmailVerified.execute();

    if (!mounted) return;

    if (_viewModel.checkEmailVerified.result case Error(:final error)) {
      _say(errorMessageOf(error, AppLocalizations.of(context)),
          isError: true);
      return;
    }

    // 명령이 completed인 것으로 넘어가지 **않는다**. 서버가 "아직 아니다"라고
    // 답해도 그 호출은 성공이므로 completed가 된다 — 그걸 통과 신호로 읽어
    // 미인증 사용자를 빈 보드 목록에 떨어뜨린 버그가 이 레포에 있었다.
    if (_viewModel.verified) {
      widget.onVerified();
      return;
    }

    _say(AppLocalizations.of(context).emailNotVerifiedYet, isError: true);
  }

  Future<void> _resendEmail() async {
    setState(() => _status = null);

    await _viewModel.sendVerificationEmail.execute();

    if (!mounted) return;

    if (_viewModel.sendVerificationEmail.result case Error(:final error)) {
      _say(errorMessageOf(error, AppLocalizations.of(context)),
          isError: true);
      return;
    }

    _say(AppLocalizations.of(context).verificationEmailSent, isError: false);
  }

  void _say(String text, {required bool isError}) =>
      setState(() => _status = (text: text, isError: isError));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return AlertDialog(
      // 본문이 문단 여럿이라 낮은 창에서 넘친다. 켜 두면 제목·본문만
      // 스크롤하고 액션 버튼은 제자리에 남는다.
      scrollable: true,
      title: Row(
        children: [
          Icon(Icons.mark_email_unread_outlined,
              color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Text(l10n.verifyYourEmail),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.verificationSentBody,
              style: theme.textTheme.bodyLarge),
          const SizedBox(height: 16),
          Text(
            l10n.clickLinkThenTap,
            style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
          ),
          if (_status case final status?) ...[
            const SizedBox(height: 16),
            StatusBanner(text: status.text, isError: status.isError),
          ],
        ],
      ),
      // 버튼마다 자기 명령만 듣는다. 하나로 묶어 Row에 넣지 않는 이유는
      // `actions`의 자식 수가 바뀌면 AlertDialog의 배치(OverflowBar)가
      // 달라지기 때문이다 — 옛 UX를 한 픽셀도 바꾸지 않으려는 쪽을 고른다.
      actions: [
        ListenableBuilder(
          listenable: _viewModel.sendVerificationEmail,
          builder: (context, _) {
            final isResending = _viewModel.sendVerificationEmail.running;
            return TextButton(
              onPressed: isResending ? null : _resendEmail,
              child: isResending
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.resendEmail),
            );
          },
        ),
        ListenableBuilder(
          listenable: _viewModel.checkEmailVerified,
          builder: (context, _) {
            final isChecking = _viewModel.checkEmailVerified.running;
            return FilledButton(
              onPressed: isChecking ? null : _checkVerification,
              child: isChecking
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.iveVerified),
            );
          },
        ),
      ],
    );
  }
}
