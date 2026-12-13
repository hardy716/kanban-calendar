import 'package:flutter/material.dart';

import '../../../domain/models/auth/auth_outcome.dart';
import '../../../utils/result.dart';
import '../view_models/change_password_viewmodel.dart';
import '../view_models/delete_account_viewmodel.dart';
import '../view_models/switch_account_viewmodel.dart';
import 'change_password_dialog.dart';
import 'switch_account_dialog.dart';
import '../../core/ui/error_feedback.dart';
import '../../core/ui/status_banner.dart';
import '../../core/localization/generated/app_localizations.dart';

/// AppBar의 더보기 메뉴. 계정에 관한 동작들이 여기 모인다.
///
/// 로그아웃처럼 아이콘을 하나 더 두지 **않는다.** 되돌릴 수 없는 동작이
/// 로그아웃 옆에 한 번의 탭 거리로 놓이면, 둘을 헷갈려 누르는 길이 생긴다.
/// 더보기 메뉴에 넣으면 최소 두 번의 조작이 필요하고, 그 뒤에 비밀번호
/// 확인까지 있다.
///
/// `ui/account/`에 사는 이유는 `LogoutButton`과 같다 — 로그인한 뒤의 화면이
/// 쓰는 위젯이지 어느 한 화면의 것이 아니다.
class AccountMenuButton extends StatelessWidget {
  const AccountMenuButton({
    super.key,
    required this.viewModel,
    required this.changePasswordViewModel,
    required this.switchAccountViewModel,
    required this.supportsAccountManagement,
  });

  final DeleteAccountViewModel viewModel;
  final ChangePasswordViewModel changePasswordViewModel;
  final SwitchAccountViewModel switchAccountViewModel;

  /// 배선이 **진짜 계정을 들고 있는가**(`AuthRepository`의 같은 이름 참고).
  ///
  /// false면 이 버튼을 아예 그리지 않는다. 여기 있는 셋 — 전환·비밀번호
  /// 변경·탈퇴 — 이 전부 계정 저장소를 전제로 하기 때문이다. 데모가 그
  /// 배선이고, 거기서는 바꿀 비밀번호도 지울 계정도 없다.
  ///
  /// **저장소를 직접 읽지 않고 받는다.** 위젯이 데이터 레이어를 아는 것도,
  /// 위젯 안에 `if (데모)`가 생기는 것도 막는다 — 이 값을 채우는 곳은
  /// 조립 지점인 `routing/router.dart`다.
  final bool supportsAccountManagement;

  @override
  Widget build(BuildContext context) {
    // 항목이 하나도 없을 메뉴는 그리지 않는다 — 눌렀을 때 빈 메뉴가 뜨는
    // 것이 더 나쁘다.
    if (!supportsAccountManagement) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);

    return PopupMenuButton<void>(
      icon: const Icon(Icons.more_vert),
      tooltip: l10n.more,
      itemBuilder: (context) => [
        PopupMenuItem<void>(
          // 메뉴를 닫은 뒤에 연다 — 닫히는 애니메이션과 겹치면 다이얼로그가
          // 메뉴의 라우트에 묶여 함께 사라진다.
          onTap: () => WidgetsBinding.instance.addPostFrameCallback(
            (_) => showSwitchAccountDialog(context, switchAccountViewModel),
          ),
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.switch_account_outlined),
            title: Text(l10n.switchAccount),
          ),
        ),
        PopupMenuItem<void>(
          onTap: () => WidgetsBinding.instance.addPostFrameCallback(
            (_) => showChangePasswordDialog(context, changePasswordViewModel),
          ),
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.password),
            title: Text(l10n.changePassword),
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<void>(
          // 메뉴를 닫은 **뒤에** 다이얼로그를 연다. 닫히는 애니메이션과
          // 겹치면 다이얼로그가 메뉴의 라우트에 묶여 함께 사라진다.
          onTap: () => WidgetsBinding.instance.addPostFrameCallback(
            (_) => showDeleteAccountDialog(context, viewModel),
          ),
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.person_remove_outlined,
              color: Theme.of(context).colorScheme.error,
            ),
            title: Text(
              l10n.deleteAccount,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ),
      ],
    );
  }
}

/// 계정 탈퇴 확인창을 띄운다.
///
/// `barrierDismissible: false`다 — 배경을 눌러 닫히는 것은 가벼운 취소지만,
/// 비밀번호를 치는 중이라면 입력을 통째로 잃는다. 나가는 길은 Cancel 하나다.
Future<void> showDeleteAccountDialog(
  BuildContext context,
  DeleteAccountViewModel viewModel,
) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeleteAccountDialog(viewModel: viewModel),
    );

/// 탈퇴 확인창. 경고 + 비밀번호 확인.
///
/// 비밀번호를 받는 이유는 둘이다. Firebase가 `delete()`에 최근 로그인을
/// 요구하기도 하고(`requires-recent-login`), 로그인한 채 자리를 비운 사이
/// 남이 계정을 지우는 것을 막아야 한다. "정말요?" 한 번보다 훨씬 강한 문이다.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.viewModel});

  final DeleteAccountViewModel viewModel;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  /// 결과 문구. 다이얼로그 **안에서** 말한다 — [StatusBanner] 머리말 참고.
  ({String text, bool isError})? _status;

  DeleteAccountViewModel get _viewModel => widget.viewModel;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() =>
          _status = (text: l10n.pleaseEnterPasswordDot, isError: true));
      return;
    }

    setState(() => _status = null);

    // 결과는 try가 아니라 command.result로 읽는다 — Command는 던지지 않는다.
    await _viewModel.deleteAccount.execute(password);

    if (!mounted) return;

    if (_viewModel.deleteAccount.result case Error(:final error)) {
      setState(
          () => _status = (text: errorMessageOf(error, l10n), isError: true));
      return;
    }

    // 명령이 completed인 것으로 넘어가지 **않는다**. 비밀번호가 틀려도 그
    // 호출은 성공이라 completed가 된다 — outcome을 봐야 한다.
    switch (_viewModel.outcome) {
      case AccountDeleted():
        // 라우터가 로그인 화면으로 걷는다. 그 전에 이 창을 닫아 둔다.
        Navigator.of(context).pop();
      case WrongPassword():
        setState(() =>
            _status = (text: l10n.incorrectPasswordDot, isError: true));
      case BlockedByGroupOwnership(:final groupNames):
        // 창을 닫지 않는다 — 사용자가 메시지를 읽고 그룹 관리 화면으로
        // 직접 이동해야 한다(Task 15의 판단. `DeleteAccountViewModel`
        // 머리말 참고).
        setState(() => _status = (
              text: l10n.blockedByGroupOwnershipDot(groupNames.join(', ')),
              isError: true,
            ));
      case null:
        break; // 실행되지 않은 명령 — 재진입이 막힌 경우다
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return AlertDialog(
      // 본문이 문단 여럿에 입력까지 있어 낮은 창에서 넘친다. 켜 두면
      // 제목·본문만 스크롤하고 액션 버튼은 제자리에 남는다.
      scrollable: true,
      title: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error),
          const SizedBox(width: 12),
          Text(l10n.deleteAccountTitle),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.deleteAccountWarning,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.enterPasswordToConfirm,
              style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
            ),
            const SizedBox(height: 16),
            ListenableBuilder(
              listenable: _viewModel.deleteAccount,
              builder: (context, _) => TextField(
                controller: _passwordController,
                autofocus: true,
                obscureText: _obscurePassword,
                enabled: !_viewModel.deleteAccount.running,
                decoration: InputDecoration(
                  labelText: l10n.password,
                  prefixIcon: const Icon(Icons.lock_outlined),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword
                        ? Icons.visibility_off
                        : Icons.visibility),
                    onPressed: () => setState(
                        () => _obscurePassword = !_obscurePassword),
                  ),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onSubmitted: (_) => _submit(),
              ),
            ),
            if (_status case final status?) ...[
              const SizedBox(height: 16),
              StatusBanner(text: status.text, isError: status.isError),
            ],
          ],
        ),
      ),
      actions: [
        ListenableBuilder(
          listenable: _viewModel.deleteAccount,
          builder: (context, _) {
            final isDeleting = _viewModel.deleteAccount.running;
            return TextButton(
              // 지우는 중에는 취소할 수 없다. 데이터 삭제가 이미 시작됐을 수
              // 있고, 중간에 창을 걷으면 사용자는 어디까지 지워졌는지 알 길이
              // 없다.
              onPressed: isDeleting ? null : () => Navigator.of(context).pop(),
              child: Text(l10n.cancel),
            );
          },
        ),
        ListenableBuilder(
          listenable: _viewModel.deleteAccount,
          builder: (context, _) {
            final isDeleting = _viewModel.deleteAccount.running;
            return FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.error,
                foregroundColor: theme.colorScheme.onError,
              ),
              onPressed: isDeleting ? null : _submit,
              child: isDeleting
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.delete),
            );
          },
        ),
      ],
    );
  }
}
