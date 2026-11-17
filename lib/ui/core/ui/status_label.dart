import '../../../domain/models/task/task_status.dart';
import '../localization/generated/app_localizations.dart';

/// [TaskStatus]를 화면에 보일 문구로 바꾼다.
///
/// 도메인 열거형이 들고 있던 `label`이 여기로 내려왔다. `AppError`를
/// `errorMessage`가 받아 문구로 바꾸는 것과 같은 구조다 — **무엇인지는
/// 도메인이 정하고, 그것을 무슨 말로 부르는지는 UI가 정한다.**
///
/// `switch`를 쓰고 `default`를 두지 않는다. 열거형에 칸이 하나 추가되면
/// 컴파일이 깨져서 번역 누락이 빌드 시점에 드러난다 — Map으로 두면
/// 런타임에 빈 문자열이 나가고 아무도 모른다.
String statusLabel(TaskStatus status, AppLocalizations l10n) =>
    switch (status) {
      TaskStatus.backlog => l10n.statusBacklog,
      TaskStatus.ready => l10n.statusReady,
      TaskStatus.inProgress => l10n.statusInProgress,
      TaskStatus.inReview => l10n.statusInReview,
      TaskStatus.done => l10n.statusDone,
      TaskStatus.fix => l10n.statusFix,
    };
