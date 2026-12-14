import 'package:flutter/material.dart';

import '../../../data/repositories/group/group_repository.dart';
import '../../../domain/models/group/board_scope.dart';
import '../../../utils/result.dart';
import '../../core/localization/generated/app_localizations.dart';
import '../../core/ui/error_feedback.dart';
import '../view_models/group_viewmodel.dart';

/// 그룹 만들기 창을 띄운다.
///
/// `board_add_button.dart`의 "보드 추가" 다이얼로그와 같은 모양이다 — 로컬
/// 상태(`TextEditingController`) 하나와 즉시 닫기 + 실패 시 스낵바. 창
/// 안에서 결과를 기다려야 하는 코드 참여 창(`join_group_dialog.dart`)과
/// 달리, 그룹 만들기는 실패할 이유가 사실상 없다(이름 길이 정도) — 그래서
/// 더 무거운 패턴을 끌어오지 않는다.
///
/// **만든 사람이 즉시 admin 멤버가 된다**(`GroupRepository.create`의
/// dartdoc). 그래서 성공하면 바로 그 그룹을 선택한다 — 만들고 나서도
/// 계속 My를 보고 있으면 "방금 만든 그룹이 어디 갔지?"가 된다.
void showCreateGroupDialog(
  BuildContext context, {
  required GroupRepository groupRepository,
  required GroupViewModel groupViewModel,
  required String ownerId,
}) {
  final controller = TextEditingController();

  showDialog<void>(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);

      // 엔터 키와 버튼이 한 경로를 쓴다 — `board_add_button.dart`와 같은
      // 이유(따로 두면 갈라진다, 실제로 그런 버그가 있었다).
      Future<void> submit() async {
        // 빈 이름은 막는다(필수 검증 3) — trim 뒤 비었으면 아무것도 하지
        // 않는다. 50자 초과는 아래 TextField의 maxLength가 입력 단계에서
        // 막아, 여기서는 "저장했더니 잘렸다"는 경우 자체가 생기지 않는다.
        final name = controller.text.trim();
        if (name.isEmpty) return;

        // 다이얼로그를 먼저 닫는다. await 뒤에 닫으면, 그 사이 사용자가
        // 이미 다른 방법으로 닫았을 때 pop()이 엉뚱한 라우트를 닫는다 —
        // `board_add_button.dart`와 같은 이유.
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();

        final result =
            await groupRepository.create(ownerId: ownerId, name: name);
        switch (result) {
          case Ok(:final value):
            await groupViewModel.selectScope(GroupScope(value.id));
          case Error(:final error):
            showAppErrorOn(messenger, error, l10n);
        }
      }

      return AlertDialog(
        // 한 줄짜리 내용이지만 아주 낮은 창에서는 이것도 넘친다 — 같은
        // 파일군의 다른 다이얼로그와 동작을 맞춘다.
        scrollable: true,
        title: Text(l10n.createGroup),
        content: TextField(
          controller: controller,
          // 50자 제한(필수 검증 3) — `groups/{gid}.name`의 서버 쪽
          // `boundedText(..., 50)` 한도와 같다. 입력 단계에서 막아야
          // "쓸 수 있는 줄 알았는데 저장이 안 된다"는 혼란이 없다.
          maxLength: 50,
          decoration: InputDecoration(
            labelText: l10n.groupName,
            hintText: l10n.enterGroupName,
          ),
          autofocus: true,
          onSubmitted: (_) => submit(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: submit,
            child: Text(l10n.create),
          ),
        ],
      );
    },
  );
}
