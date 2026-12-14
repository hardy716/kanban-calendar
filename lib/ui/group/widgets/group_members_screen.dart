import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:go_router/go_router.dart';

import '../../../routing/routes.dart';
import '../../../domain/models/group/group_member.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../domain/models/group/invite_code.dart';
import '../../core/localization/generated/app_localizations.dart';
import '../../core/ui/date_labels.dart';
import '../../core/ui/error_feedback.dart';
import '../../core/ui/role_label.dart';
import '../../../utils/result.dart';
import '../view_models/group_members_viewmodel.dart';

/// 그룹 멤버·역할·초대 코드 관리 화면(Task 11).
///
/// **StatefulWidget인 이유**는 `BoardListScreen`·`KanbanScreen`과 같다 —
/// 라우터가 라우트를 그릴 때마다 [GroupMembersViewModel]을 새로 만들어
/// 넘기므로, 그 스트림 구독을 끊을 자리가 이 화면뿐이다.
///
/// **역할 게이팅은 전부 [GroupMembersViewModel]이 결정하고, 이 화면은
/// 그 결과만 그린다.** `amAdmin`이 false면 초대 코드 섹션 자체가 없고,
/// 각 멤버 행의 메뉴도 그려지지 않는다 — viewer·editor에게는 읽기 전용
/// 멤버 목록만 남는다(Task 11 필수 검증 1).
class GroupMembersScreen extends StatefulWidget {
  const GroupMembersScreen({super.key, required this.viewModel});

  final GroupMembersViewModel viewModel;

  @override
  State<GroupMembersScreen> createState() => _GroupMembersScreenState();
}

class _GroupMembersScreenState extends State<GroupMembersScreen> {
  @override
  void didUpdateWidget(covariant GroupMembersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.dispose();
    }
  }

  @override
  void dispose() {
    widget.viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewModel = widget.viewModel;

    return Scaffold(
      appBar: AppBar(
        // **명시적 뒤로가기다.** `/groups/:id/members`는 `/calendar`처럼
        // 최상위 라우트라 `/boards`의 자식이 아니고(`Routes.groupMembersPath`
        // 참고), `goNamed`로 들어오면 스택이 교체되어 pop할 곳이 남지 않는다.
        // 그러면 `AppBar`의 자동 `leading`은 아무것도 그리지 않는데, 이
        // 화면에는 다른 네비게이션 수단이 없어서 앱을 다시 띄우는 것 말고
        // 빠져나올 길이 없어진다 — 실제로 그 상태에 갇힌 것을 보고 고쳤다.
        //
        // `calendar_screen.dart`가 같은 모양의 라우트에서 같은 결론에 이미
        // 도달해 있다. 그 머리말과 이 주석이 서로를 가리킨다.
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: l10n.boards,
          onPressed: () => context.goNamed(Routes.boardListName),
        ),
        title: Text(viewModel.group.name),
      ),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          if (viewModel.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                l10n.groupMembersTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              for (final member in viewModel.members)
                _MemberTile(
                  key: ValueKey(member.uid),
                  member: member,
                  viewModel: viewModel,
                ),
              // 초대 코드 섹션은 **관리자만** 본다 — viewer·editor에게는
              // 위의 읽기 전용 멤버 목록만 보인다(Task 11 필수 검증 1).
              if (viewModel.amAdmin) ...[
                const Divider(height: 32),
                Text(
                  l10n.inviteCodesSectionTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _InviteCodeSection(viewModel: viewModel),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// 멤버 한 명. 관리자에게만 역할 변경·추방(또는 탈퇴) 메뉴가 붙는다.
class _MemberTile extends StatelessWidget {
  const _MemberTile({
    super.key,
    required this.member,
    required this.viewModel,
  });

  final GroupMember member;
  final GroupMembersViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isOwner = viewModel.isOwner(member.uid);

    return ListTile(
      // 멤버 문서에는 uid만 있다 — 표시 이름을 보여주려면 별도의 사용자
      // 디렉터리(이메일·닉네임 조회)가 필요한데, 이 계획 범위 밖이다.
      title: Text(member.uid, overflow: TextOverflow.ellipsis),
      subtitle: Row(
        children: [
          Flexible(child: Text(roleLabel(member.role, l10n))),
          if (isOwner) ...[
            const SizedBox(width: 8),
            Chip(
              label: Text(l10n.ownerBadge),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ],
        ],
      ),
      trailing: viewModel.amAdmin
          ? _MemberActionsMenu(member: member, viewModel: viewModel)
          : null,
    );
  }
}

/// 한 멤버 행의 관리자 메뉴 선택지. 역할 셋 + 추방/탈퇴 하나.
sealed class _MemberAction {
  const _MemberAction();
}

class _SetRoleAction extends _MemberAction {
  const _SetRoleAction(this.role);
  final GroupRole role;
}

class _RemoveAction extends _MemberAction {
  const _RemoveAction();
}

/// 멤버 한 명에 대한 관리자 메뉴.
///
/// 트레일링에 **아이콘 하나**만 쓴다 — 역할 변경 버튼 셋과 추방 버튼을
/// 가로로 늘어놓으면 360px 폭에서 멤버 목록 행이 넘친다. 메뉴 하나로
/// 묶으면 폭과 무관하게 항상 들어간다.
class _MemberActionsMenu extends StatelessWidget {
  const _MemberActionsMenu({required this.member, required this.viewModel});

  final GroupMember member;
  final GroupMembersViewModel viewModel;

  bool get _isSelf => member.uid == viewModel.myUid;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return PopupMenuButton<_MemberAction>(
      icon: const Icon(Icons.more_vert),
      onSelected: (action) => _handle(context, action),
      itemBuilder: (context) => [
        for (final role in GroupRole.values)
          CheckedPopupMenuItem<_MemberAction>(
            value: _SetRoleAction(role),
            checked: member.role == role,
            // **관리자는 자기 역할을 못 바꾼다**(Task 11 필수 검증 2) —
            // 비활성으로 둬서 규칙이 거부할 조작이 애초에 눌리지 않게
            // 한다.
            enabled: !_isSelf,
            child: Text(roleLabel(role, l10n)),
          ),
        const PopupMenuDivider(),
        PopupMenuItem<_MemberAction>(
          value: const _RemoveAction(),
          // **소유자는 누구도(본인 포함) 추방할 수 없다**(Task 11 필수
          // 검증 3).
          enabled: !viewModel.isOwner(member.uid),
          child: Text(_isSelf ? l10n.leaveGroupAction : l10n.removeMemberAction),
        ),
      ],
    );
  }

  Future<void> _handle(BuildContext context, _MemberAction action) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);

    switch (action) {
      case _SetRoleAction(:final role):
        await viewModel.setRole
            .execute(SetMemberRoleArgs(uid: member.uid, role: role));
        if (viewModel.setRole.result case Error(:final error)) {
          showAppErrorOn(messenger, error, l10n);
        }
      case _RemoveAction():
        await viewModel.removeMember.execute(member.uid);
        if (viewModel.removeMember.result case Error(:final error)) {
          showAppErrorOn(messenger, error, l10n);
        }
    }
  }
}

/// 관리자 전용 초대 코드 섹션.
///
/// **코드 하나만 보여준다.** `inviteCodes`는 쿼리를 전면 금지하므로
/// (`InviteRepository`의 머리말 — 코드 자체가 비밀이라 목록을 만들 수
/// 없다) 이 화면이 들고 있을 수 있는 것은 "방금 만든 코드"뿐이다. 아직
/// 하나도 안 만들었으면 안내문을, 만들었으면 코드·만료일·남은 사용
/// 횟수·복사·폐기를 보여준다.
class _InviteCodeSection extends StatelessWidget {
  const _InviteCodeSection({required this.viewModel});

  final GroupMembersViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final code = viewModel.activeInviteCode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (code == null)
          Text(l10n.noActiveInviteCode)
        else
          _InviteCodeCard(code: code, viewModel: viewModel),
        const SizedBox(height: 12),
        // 360px에서 두 버튼을 Row로 두면 넘친다 — OverflowBar가 좁은
        // 폭에서 세로로 접는다(`task_dialog.dart`의 액션 줄과 같은 선택).
        OverflowBar(
          spacing: 8,
          overflowSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: () => _create(context, GroupRole.editor),
              child: Text(l10n.inviteAsEditor),
            ),
            OutlinedButton(
              onPressed: () => _create(context, GroupRole.viewer),
              child: Text(l10n.inviteAsViewer),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _create(BuildContext context, GroupRole role) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);

    await viewModel.createInviteCode.execute(role);

    if (viewModel.createInviteCode.result case Error(:final error)) {
      showAppErrorOn(messenger, error, l10n);
    }
  }
}

class _InviteCodeCard extends StatelessWidget {
  const _InviteCodeCard({required this.code, required this.viewModel});

  final InviteCode code;
  final GroupMembersViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final remaining = code.maxUses - code.useCount;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    code.code,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                      decoration:
                          code.revoked ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy),
                  tooltip: l10n.copyCode,
                  onPressed: () => _copy(context),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (code.revoked)
              Text(
                l10n.inviteCodeRevokedLabel,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.error),
              )
            else ...[
              // 만료·사용 횟수를 **둘 다** 보여준다(Task 11 필수 검증 4) —
              // 보이지 않는 만료는 아무도 코드를 언제 바꿔야 할지 모른다.
              Text(
                l10n.inviteCodeExpiresOn(
                  numericDateLabel(code.expiresAt, locale),
                ),
              ),
              Text(
                l10n.inviteCodeUsesLeft(
                  remaining < 0 ? 0 : remaining,
                  code.maxUses,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => _revoke(context),
                child: Text(l10n.revokeInviteCode),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _copy(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: code.code));
    messenger.showSnackBar(SnackBar(content: Text(l10n.codeCopied)));
  }

  Future<void> _revoke(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);

    await viewModel.revokeInviteCode.execute();

    if (viewModel.revokeInviteCode.result case Error(:final error)) {
      showAppErrorOn(messenger, error, l10n);
    }
  }
}
