import '../../../domain/models/group/group_role.dart';
import '../localization/generated/app_localizations.dart';

/// [GroupRole]을 화면에 보일 문구로 바꾼다.
///
/// `status_label.dart`(`TaskStatus` -> 문구)와 같은 자리다 — 무엇인지는
/// 도메인(`GroupRole`, 표시 문구를 담지 않는 이유는 그 열거형의 dartdoc)이
/// 정하고, 그것을 무슨 말로 부르는지는 UI가 정한다.
///
/// `switch`를 쓰고 `default`를 두지 않는다 — 역할이 하나 추가되면 컴파일이
/// 깨져서 번역 누락이 빌드 시점에 드러난다.
String roleLabel(GroupRole role, AppLocalizations l10n) => switch (role) {
  GroupRole.admin => l10n.roleAdmin,
  GroupRole.editor => l10n.roleEditor,
  GroupRole.viewer => l10n.roleViewer,
};
