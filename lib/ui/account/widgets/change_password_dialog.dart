import 'package:flutter/material.dart';

import '../../../domain/models/auth/auth_outcome.dart';
import '../../../domain/models/auth/credential_policy.dart';
import '../../../utils/result.dart';
import '../view_models/change_password_viewmodel.dart';
import '../../core/ui/error_feedback.dart';
import '../../core/ui/status_banner.dart';

/// 비밀번호 변경 확인창을 띄운다.
Future<void> showChangePasswordDialog(
  BuildContext context,
  ChangePasswordViewModel viewModel,
) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ChangePasswordDialog(viewModel: viewModel),
    );

/// 현재 비밀번호 + 새 비밀번호(확인 포함).
///
/// **현재 비밀번호에는 정책을 걸지 않는다.** 그것은 이미 존재하는 값이고,
/// 정책은 그것이 만들어진 뒤에 생겼을 수 있다. 검사하면 서버에서는 멀쩡한
/// 비밀번호를 쓰는 사람이 바꾸지도 못하고 갇힌다 — 정책을 도입한 바로 그
/// 사람들이 먼저 막힌다. 새 비밀번호에만 건다.
class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog({required this.viewModel});

  final ChangePasswordViewModel viewModel;

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscure = true;

  ({String text, bool isError})? _status;

  ChangePasswordViewModel get _viewModel => widget.viewModel;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _status = null);

    await _viewModel.changePassword.execute(
      ChangePasswordArgs(
        currentPassword: _currentController.text,
        newPassword: _newController.text,
      ),
    );

    if (!mounted) return;

    if (_viewModel.changePassword.result case Error(:final error)) {
      setState(() => _status = (text: errorMessageOf(error), isError: true));
      return;
    }

    // 명령이 completed인 것으로 넘어가지 **않는다**. 현재 비밀번호가 틀려도
    // 그 호출은 성공이라 completed가 된다 — outcome을 봐야 한다.
    switch (_viewModel.outcome) {
      case PasswordChanged():
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password changed.')),
        );
      case WrongCurrentPassword():
        setState(() =>
            _status = (text: 'Current password is incorrect.', isError: true));
      case NewPasswordTooWeak():
        setState(() => _status =
            (text: 'The server rejected that password. Try a different one.',
             isError: true));
      case null:
        break; // 실행되지 않은 명령 — 재진입이 막힌 경우다
    }
  }

  String? _newPasswordMessage(String? value) => switch (
      validateNewPassword(value)) {
        null => null,
        PasswordProblem.empty => 'Please enter a new password',
        PasswordProblem.tooShort => 'Use at least $minPasswordLength characters',
        PasswordProblem.missingLowercase =>
          'Include at least one lowercase letter',
        PasswordProblem.missingDigit => 'Include at least one number',
        PasswordProblem.missingSymbol =>
          'Include at least one symbol (e.g. ! @ #)',
      };

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String? Function(String?) validator,
    bool autofocus = false,
    Widget? suffix,
  }) =>
      TextFormField(
        controller: controller,
        autofocus: autofocus,
        obscureText: _obscure,
        enabled: !_viewModel.changePassword.running,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.lock_outlined),
          suffixIcon: suffix,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
        validator: validator,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      // 입력이 셋이라 낮은 창에서 넘친다. 켜 두면 본문만 스크롤하고 액션
      // 버튼은 제자리에 남는다.
      scrollable: true,
      title: Row(
        children: [
          Icon(Icons.password, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          const Flexible(child: Text('Change Password')),
        ],
      ),
      content: ListenableBuilder(
        listenable: _viewModel.changePassword,
        // 폭을 **정해 준다.** 입력 셋뿐인 본문은 고유 폭이 없어서, 두지
        // 않으면 AlertDialog가 최소 폭으로 줄어들고 "Confirm new password"
        // 같은 라벨이 잘린다.
        //
        // 화면 크기를 직접 재지 않고 **제약을 타고 내려오게** 한다.
        // `maxFinite`는 들어온 maxWidth를 그대로 받으므로 좁은 화면에서
        // 저절로 줄고, 바깥의 `ConstrainedBox`가 넓은 화면에서 380으로
        // 막는다. MediaQuery로 빼기 계산을 하면 다이얼로그 여백이 바뀔 때
        // 조용히 어긋난다 — 실제로 360px에서 164px 넘쳤다.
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
                _field(
                  controller: _currentController,
                  label: 'Current password',
                  autofocus: true,
                  // 정책을 걸지 않는다 — 머리말 참고.
                  validator: (value) => value == null || value.isEmpty
                      ? 'Please enter your current password'
                      : null,
                  suffix: IconButton(
                    icon: Icon(
                        _obscure ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                const SizedBox(height: 16),
                _field(
                  controller: _newController,
                  label: 'New password',
                  validator: _newPasswordMessage,
                ),
                const SizedBox(height: 16),
                _field(
                  controller: _confirmController,
                  label: 'Confirm new password',
                  // 오타로 자기 계정을 잠그는 것을 막는 유일한 수단이다.
                  validator: (value) => value != _newController.text
                      ? 'Passwords do not match'
                      : null,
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
          listenable: _viewModel.changePassword,
          builder: (context, _) => TextButton(
            onPressed: _viewModel.changePassword.running
                ? null
                : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ),
        ListenableBuilder(
          listenable: _viewModel.changePassword,
          builder: (context, _) {
            final isSaving = _viewModel.changePassword.running;
            return FilledButton(
              onPressed: isSaving ? null : _submit,
              child: isSaving
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Change'),
            );
          },
        ),
      ],
    );
  }
}
