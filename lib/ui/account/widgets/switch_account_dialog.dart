import 'package:flutter/material.dart';

import '../../../domain/models/auth/auth_outcome.dart';
import '../../../domain/models/auth/credential_policy.dart';
import '../../../utils/result.dart';
import '../view_models/switch_account_viewmodel.dart';
import '../../core/localization/generated/app_localizations.dart';
import '../../core/ui/error_feedback.dart';
import '../../core/ui/status_banner.dart';

/// 다른 계정으로 갈아타는 창을 띄운다.
///
/// `barrierDismissible: false`다 — 비밀번호를 치는 중에 배경을 눌러 닫히면
/// 입력을 통째로 잃는다. 나가는 길은 Cancel 하나다(비밀번호 변경창과 같다).
Future<void> showSwitchAccountDialog(
  BuildContext context,
  SwitchAccountViewModel viewModel,
) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SwitchAccountDialog(viewModel: viewModel),
    );

/// 이메일 + 비밀번호를 받아 그 계정으로 갈아탄다.
///
/// **로그인 화면의 폼을 가져다 쓰지 않는다.** 그 폼은 가입 모드 전환, 비밀번호
/// 재설정, 인증 대기 다이얼로그까지 들고 있는 459줄짜리 위젯이라 이 창에
/// 필요 없는 길이 대부분이고, 끌어오면 `ui/account/`가 `ui/login/`을 알게
/// 되어 두 단위가 한 덩어리가 된다. 공유해야 하는 것은 폼이 아니라 **정책**
/// 이고, 그쪽은 이미 `domain/models/auth/credential_policy.dart` 한 벌이다.
class _SwitchAccountDialog extends StatefulWidget {
  const _SwitchAccountDialog({required this.viewModel});

  final SwitchAccountViewModel viewModel;

  @override
  State<_SwitchAccountDialog> createState() => _SwitchAccountDialogState();
}

class _SwitchAccountDialogState extends State<_SwitchAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;

  /// 결과 문구. 창 **안에서** 말한다 — [StatusBanner] 머리말 참고.
  ({String text, bool isError})? _status;

  SwitchAccountViewModel get _viewModel => widget.viewModel;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final l10n = AppLocalizations.of(context);
    // 메신저를 미리 잡는다 — 성공하면 이 창이 닫히고, 이어서 라우터가
    // 화면을 갈아 끼우므로 await 뒤의 context는 죽어 있을 수 있다.
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    setState(() => _status = null);

    await _viewModel.switchAccount.execute(
      SwitchAccountArgs(
        email: _emailController.text,
        password: _passwordController.text,
      ),
    );

    if (!mounted) return;

    if (_viewModel.switchAccount.result case Error(:final error)) {
      setState(
          () => _status = (text: errorMessageOf(error, l10n), isError: true));
      return;
    }

    // 명령이 completed인 것으로 넘어가지 **않는다**. 비밀번호가 틀려도 그
    // 호출은 성공이라 completed가 된다 — outcome을 봐야 한다.
    switch (_viewModel.outcome) {
      case AccountSwitched():
        navigator.pop();
        messenger.showSnackBar(SnackBar(
          content: Text(l10n.signedInAs(_emailController.text.trim())),
        ));
      case SwitchNeedsEmailVerification():
        // 세션은 **이미** 그 계정으로 바뀌었고 미인증이라 라우터가 로그인
        // 화면으로 보낸다. 창을 붙들고 있으면 사라지는 화면 위에 떠 있게
        // 되므로 닫고, 무슨 일이 일어났는지는 스낵바로 말한다.
        navigator.pop();
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.switchNeedsVerification)),
        );
      case SameAccount():
        setState(() =>
            _status = (text: l10n.alreadySignedInAsThis, isError: true));
      case SwitchCredentialsRejected():
        setState(() =>
            _status = (text: l10n.invalidEmailOrPassword, isError: true));
      case null:
        break; // 실행되지 않은 명령 — 재진입이 막힌 경우다
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final currentEmail = _viewModel.currentEmail;

    return AlertDialog(
      // 입력 둘에 안내 문단까지 있어 낮은 창에서 넘친다. 켜 두면 본문만
      // 스크롤하고 액션 버튼은 제자리에 남는다.
      scrollable: true,
      title: Row(
        children: [
          Icon(Icons.switch_account_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Flexible(child: Text(l10n.switchAccountTitle)),
        ],
      ),
      content: ListenableBuilder(
        listenable: _viewModel.switchAccount,
        // 폭을 정해 준다 — 입력 둘뿐인 본문은 고유 폭이 없어서, 두지 않으면
        // AlertDialog가 최소 폭으로 줄어 라벨이 잘린다(비밀번호 변경창과
        // 같은 이유, 그 파일의 주석 참고).
        builder: (context, _) => ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: SizedBox(
            width: double.maxFinite,
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 무엇을 잃는지 먼저 말한다. 전환은 지금 쓰고 있는 세션을
                  // 건드리는 유일한 동작이다.
                  if (currentEmail != null)
                    Text(
                      l10n.switchAccountBody(currentEmail),
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.7)),
                    ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _emailController,
                    autofocus: true,
                    enabled: !_viewModel.switchAccount.running,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: l10n.email,
                      hintText: l10n.enterYourEmail,
                      prefixIcon: const Icon(Icons.email_outlined),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    // 로그인 폼과 **같은 한 벌**을 쓴다. 정책이 화면마다
                    // 다르게 말하면 사용자는 어느 쪽이 맞는지 알 수 없다.
                    validator: (value) =>
                        emailProblemMessage(validateEmail(value), l10n),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordController,
                    enabled: !_viewModel.switchAccount.running,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: l10n.password,
                      hintText: l10n.enterYourPassword,
                      prefixIcon: const Icon(Icons.lock_outlined),
                      suffixIcon: IconButton(
                        icon: Icon(_obscure
                            ? Icons.visibility_off
                            : Icons.visibility),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    onFieldSubmitted: (_) => _submit(),
                    validator: (value) => passwordProblemMessage(
                        validateNewPassword(value), l10n),
                  ),
                  if (_status case final status?) ...[
                    const SizedBox(height: 16),
                    StatusBanner(text: status.text, isError: status.isError),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      actions: [
        ListenableBuilder(
          listenable: _viewModel.switchAccount,
          builder: (context, _) => TextButton(
            onPressed: _viewModel.switchAccount.running
                ? null
                : () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
        ),
        ListenableBuilder(
          listenable: _viewModel.switchAccount,
          builder: (context, _) {
            final isBusy = _viewModel.switchAccount.running;
            return FilledButton(
              onPressed: isBusy ? null : _submit,
              child: isBusy
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.login),
            );
          },
        ),
      ],
    );
  }
}
