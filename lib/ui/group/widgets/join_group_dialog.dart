import 'package:flutter/material.dart';

import '../../../data/repositories/group/invite_repository.dart';
import '../../../domain/models/group/board_scope.dart';
import '../../../domain/use_cases/group/join_group_use_case.dart';
import '../../../utils/result.dart';
import '../../core/localization/generated/app_localizations.dart';
import '../../core/ui/error_feedback.dart';
import '../view_models/group_viewmodel.dart';

/// 코드로 그룹에 참여하는 창을 띄운다.
///
/// `switch_account_dialog.dart`와 같은 모양이다 — 입력이 틀렸을 때 창을
/// 닫지 않고 **그 안에서** 말해야 다시 시도할 수 있다. 그래서 `board_add_
/// button.dart`의 "닫고 나서 스낵바" 패턴 대신, `_errorText`를 들고 있는
/// `StatefulWidget`을 쓴다. 이 창 하나만을 위한 로직이라 별도 ViewModel
/// 파일은 두지 않는다 — Command가 주는 이득(재진입 방지·`running` 표시)은
/// 지역 변수 둘(`_submitting`·`_errorText`)로 충분히 재현된다.
Future<void> showJoinGroupDialog(
  BuildContext context, {
  required JoinGroupUseCase joinGroupUseCase,
  required GroupViewModel groupViewModel,
  required String uid,
}) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _JoinGroupDialog(
        joinGroupUseCase: joinGroupUseCase,
        groupViewModel: groupViewModel,
        uid: uid,
      ),
    );

class _JoinGroupDialog extends StatefulWidget {
  const _JoinGroupDialog({
    required this.joinGroupUseCase,
    required this.groupViewModel,
    required this.uid,
  });

  final JoinGroupUseCase joinGroupUseCase;
  final GroupViewModel groupViewModel;
  final String uid;

  @override
  State<_JoinGroupDialog> createState() => _JoinGroupDialogState();
}

class _JoinGroupDialogState extends State<_JoinGroupDialog> {
  final _controller = TextEditingController();
  bool _submitting = false;
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return; // 재진입 방지 — Command._execute와 같은 가드.

    // 코드는 대문자+숫자만 쓰지만(Task 4) 입력은 대소문자를 가리지 않는다
    // (필수 검증 4) — 소리 내 불러준 코드를 소문자로 치는 사람이 흔하다.
    final code = _controller.text.trim().toUpperCase();
    if (code.isEmpty) return;

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    final result =
        await widget.joinGroupUseCase.call(code: code, uid: widget.uid);

    if (!mounted) return;

    switch (result) {
      case Ok(:final value):
        // 이미 멤버인 그룹의 코드를 다시 써도 이 분기를 탄다(필수 검증
        // 2) — `InviteRepository.join`의 멱등 계약이 Ok를 그대로 주므로
        // 여기서 "이미 가입했다"와 "방금 가입했다"를 가를 필요가 없다.
        await widget.groupViewModel.selectScope(GroupScope(value));
        if (!mounted) return;
        Navigator.of(context).pop();
      case Error(:final error):
        final l10n = AppLocalizations.of(context);
        setState(() {
          _submitting = false;
          // **"없는 코드"와 "쓸 수 없는 코드"(만료·소진·폐기)를 구분하지
          // 않는다**(필수 검증 1). 이 결정은 여기서 새로 내리는 것이
          // 아니라 `invite_repository.dart`의 `InviteCodeInvalidException`
          // dartdoc이 이미 내린 결정을 UI까지 끌고 오는 것이다 — 구분하면
          // 코드의 존재 여부 자체가 새어 나가, 8자 공간이
          // `Random.secure()`로 사실상 추측 불가능해도(29^8 ≈ 5000억)
          // "이 추측이 존재하는 코드에 가까운가"를 공격자에게 알려주는
          // 오라클이 생긴다. 추측 난이도가 아니라 그 오라클 자체가 막아야
          // 할 위험이다.
          _errorText = (error is InviteCodeNotFoundException ||
                  error is InviteCodeInvalidException)
              ? l10n.invalidOrExpiredInviteCode
              : errorMessageOf(error, l10n);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return AlertDialog(
      scrollable: true,
      title: Text(l10n.joinGroupByCode),
      content: ConstrainedBox(
        // 폭을 정해 준다 — 입력 하나뿐인 본문은 고유 폭이 없어서, 두지
        // 않으면 AlertDialog가 최소 폭으로 줄어든다(`change_password_
        // dialog.dart`와 같은 이유).
        constraints: const BoxConstraints(maxWidth: 380),
        child: SizedBox(
          width: double.maxFinite,
          child: TextField(
            controller: _controller,
            autofocus: true,
            enabled: !_submitting,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: l10n.inviteCode,
              hintText: l10n.enterInviteCode,
              errorText: _errorText,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.join),
        ),
      ],
    );
  }
}
