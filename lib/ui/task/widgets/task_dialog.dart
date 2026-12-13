import 'package:flutter/material.dart';

import '../../core/ui/dates.dart';
import '../../core/ui/breakpoints.dart';
import '../../core/ui/date_accent.dart';
import '../../core/ui/date_labels.dart';
import '../../../domain/models/task/recurrence.dart';
import '../../../domain/models/task/task.dart';
import '../../../domain/models/task/task_status.dart';
import '../../core/localization/generated/app_localizations.dart';
import '../../core/ui/read_only_banner.dart';
import '../../core/ui/status_label.dart';
import 'recurrence_field.dart';

/// 보드 선택기(다이얼로그, 나중에 다른 선택 UI)가 공통으로 쓰는 읽기 전용
/// 투영. `BoardOption`(features/board)과 구조적으로 동일하지만 이 피처가
/// features/board를 끌어들이지 않도록 따로 정의한다 — 호출부가 그대로
/// 넘길 수 있다(구조적 타이핑).
typedef TaskBoardOption = ({String id, String name});

class TaskDialog extends StatefulWidget {
  final Task? task;
  final TaskStatus initialStatus;
  final String boardId;

  /// 보드 선택기에 띄울 선택지. 비어 있으면(기본값) 선택기를 그리지 않는다 —
  /// 기존의 단일 보드 칸반 호출부는 영향 없음(D-k).
  final List<TaskBoardOption> boardOptions;

  /// 새 태스크의 시작/마감일 초깃값. 편집 중인 기존 태스크가 있으면
  /// 무시된다 — initState의 분기 참고.
  final DateTime? initialStartDate;
  final DateTime? initialDueDate;

  /// viewer 읽기 전용(Task 13). true면 모든 입력이 막히고 저장 버튼
  /// 자체가 없다 — "무엇이 저장을 막는가"는 [_TaskDialogState.build]의
  /// `IgnorePointer` 주석을 참고. 이 다이얼로그는 Repository를 전혀
  /// 모르는 순수 폼이라(머리말 어디에도 `Repository`/`UseCase` 의존성이
  /// 없다) 역할 판단을 스스로 하지 않는다 — 호출부(`KanbanBoardView`
  /// 등)가 `KanbanViewModel.isReadOnly`를 보고 이 값을 건넨다.
  final bool readOnly;

  const TaskDialog({
    super.key,
    this.task,
    required this.initialStatus,
    required this.boardId,
    this.boardOptions = const [],
    this.initialStartDate,
    this.initialDueDate,
    this.readOnly = false,
  });

  @override
  State<TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<TaskDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late TaskStatus _selectedStatus;
  DateTime? _startDate;
  DateTime? _dueDate;
  String? _dateError;
  String? _selectedBoardId;
  Recurrence? _recurrence;
  DateTime? _recurrenceUntil;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.task?.title);
    _descriptionController = TextEditingController(text: widget.task?.description);
    _selectedStatus = widget.task?.status ?? widget.initialStatus;

    // widget.task가 null이 아닐 때만(= 편집 중) 그 안의 null 날짜를 그대로
    // 믿는다. `?? widget.initialStartDate` 식으로 쓰면 날짜 없이 저장된
    // 기존 태스크를 열 때마다 initialStartDate(새 태스크용 prefill 값)를
    // 조용히 주워 담는다 — nullable 필드에서는 task가 있고 없고로 분기해야
    // 한다(status처럼 non-nullable 필드의 `??`와는 다른 상황).
    _startDate = widget.task != null ? widget.task!.startDate : widget.initialStartDate;
    _dueDate = widget.task != null ? widget.task!.dueDate : widget.initialDueDate;
    // 반복에는 "새 태스크용 prefill" 개념이 없다 — initial* 인자가 없으므로
    // 위 두 줄과 같은 분기가 필요 없다. 새 태스크든 기존 태스크든
    // widget.task가 null이면 그냥 null이다.
    _recurrence = widget.task?.recurrence;
    _recurrenceUntil = widget.task?.recurrenceUntil;

    // 선택지가 있을 때만 선택기를 세팅한다(비어 있으면 그려지지 않으니
    // _selectedBoardId는 null로 남아야 _save()의 `??` 체인이 기존 단일 보드
    // 칸반 호출부 동작을 그대로 유지한다). 편집 중인 기존 태스크는 자기
    // 보드를 기본값으로 삼는다 — 열자마자 조용히 첫 옵션으로 바뀌면 안
    // 된다. 새 태스크는 첫 옵션을 기본값으로 삼는다(기존 동작).
    if (widget.boardOptions.isNotEmpty) {
      _selectedBoardId = widget.task?.boardId ?? widget.boardOptions.first.id;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final window = PickerDateWindow.aroundToday();

    // 저장된 날짜는 창 밖일 수 있다 — Firestore에서 직접 넣은 값이나 창이
    // 움직여 뒤처진 값. clamp 없이 넘기면 선택기가 단정문에서 죽는다.
    final stored = (isStart ? _startDate : _dueDate) ?? DateUtils.dateOnly(DateTime.now());

    final picked = await showDatePicker(
      context: context,
      initialDate: window.clamp(stored),
      firstDate: window.first,
      lastDate: window.last,
      builder: (context, child) =>
          wrapWithDateAccentTheme(context, child!),
    );

    if (picked == null) return;

    setState(() {
      if (isStart) {
        _startDate = DateUtils.dateOnly(picked);
      } else {
        _dueDate = DateUtils.dateOnly(picked);
      }
      _dateError = null;
    });
  }

  /// 반복 종료일 선택기. [_pickDate]와 같은 이유로 [PickerDateWindow]를
  /// 거친다 — 저장된 값이 창 밖이면 clamp 없이 넘길 때 선택기가 단정문에서
  /// 죽는다.
  Future<void> _pickRecurrenceUntil() async {
    final window = PickerDateWindow.aroundToday();
    final stored = _recurrenceUntil ?? DateUtils.dateOnly(DateTime.now());

    final picked = await showDatePicker(
      context: context,
      initialDate: window.clamp(stored),
      firstDate: window.first,
      lastDate: window.last,
      builder: (context, child) => wrapWithDateAccentTheme(context, child!),
    );

    if (picked == null) return;

    setState(() {
      _recurrenceUntil = DateUtils.dateOnly(picked);
    });
  }

  void _save() {
    // 읽기 전용에서는 저장 버튼 자체가 안 그려지지만(아래 build의
    // OverflowBar), 다른 경로(예: 키보드 단축키)로 불려도 막는다 — 방어선을
    // 하나로만 두지 않는다.
    if (widget.readOnly) return;
    if (_titleController.text.trim().isEmpty) {
      return;
    }

    final start = _startDate;
    final due = _dueDate;
    if (start != null && due != null && due.isBefore(start)) {
      setState(() {
        _dateError = AppLocalizations.of(context).dueBeforeStart;
      });
      return;
    }

    final task = Task(
      id: widget.task?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      status: _selectedStatus,
      // 선택기가 그려졌다면(_selectedBoardId가 세팅돼 있다면) 사용자가 고른
      // 값이 — 편집 중 아무것도 안 바꿨어도 initState가 심어둔 기본값
      // 포함 — widget.task의 오래된 boardId보다 우선한다(D-l). 선택기가
      // 없던 호출부(boardOptions 비었음)에서는 _selectedBoardId가 null로
      // 남아 다음 단계로 넘어간다 — 기존 단일 보드 칸반 동작 그대로.
      boardId: _selectedBoardId ?? widget.task?.boardId ?? widget.boardId,
      startDate: start == null ? null : DateUtils.dateOnly(start),
      dueDate: due == null ? null : DateUtils.dateOnly(due),
      createdAt: widget.task?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
      recurrence: _recurrence,
      recurrenceUntil: _recurrenceUntil,
    );

    Navigator.of(context).pop(task);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    // 제목과 액션은 고정하고 **가운데 내용만** 스크롤한다.
    //
    // 예전에는 셋 전부가 SingleChildScrollView 안에 있었다. 창이 낮으면
    // 내용이 넘치면서 Save/Cancel이 같이 아래로 밀려나, 다이얼로그는
    // 화면 안에 멀쩡히 있는데 저장할 방법이 없어 보였다(macOS 800x632에서
    // 발견). 스크롤하면 닿기는 하지만 그걸 알 방법이 없다.
    //
    // Material의 AlertDialog가 원래 이 모양이다 — 제목/액션은 고정,
    // 내용만 스크롤. 여기서 AlertDialog를 쓰지 않는 이유는 폭 800을
    // 직접 잡아야 해서다(아래 주석 참고).
    return Dialog(
      child: ConstrainedBox(
        // 600은 **큰 화면을 위한 상한**이다. 넓고 긴 창에서 다이얼로그가
        // 끝없이 길어지는 것을 막는 것이 이 값의 유일한 목적이다.
        //
        // 폰에서는 그 상한을 걷는다. 화면이 이미 상한이기 때문이다 —
        // 오히려 600이 병목이었다. 320x800에서 창은 752까지 쓸 수 있는데
        // 600에 묶이고, 좁은 폭에서 제목과 액션 줄이 접히면서 내용 영역이
        // 344까지 줄어 날짜 행이 밀려났다. 화면은 152픽셀을 놀리고 있었다.
        //
        // 폰에서 창이 화면을 거의 채우는 것은 Material이 작은 화면에
        // 권하는 모양이기도 하다.
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).width < kMobileBreakpoint
              ? double.infinity
              : 600,
        ),
        // width는 부모 제약으로 클램프된다 — 넓은 화면에서 800, 좁은 화면에서
        // 화면 폭. maxWidth 제약으로 바꾸면 넓은 화면에서 내용 크기로 줄어든다.
        child: SizedBox(
          width: 800,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  // readOnly일 때는 "수정"이 아니라 "보기"라고 말한다 —
                  // 제목이 편집을 약속하는데 정작 아무것도 저장할 수
                  // 없으면 그 자체가 읽기 전용임을 숨기는 모양이 된다.
                  widget.readOnly
                      ? l10n.viewTask
                      : (widget.task == null ? l10n.addTask : l10n.editTask),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                // **읽기 전용임을 알린다.** 아래 입력칸들이 그냥 비활성으로
                // 보이기만 하면 "고장났나?"로 읽힐 수 있다 — 이 배너가 왜
                // 고칠 수 없는지를 말로 적는다(`ReadOnlyBanner`의 dartdoc).
                if (widget.readOnly) ...[
                  const SizedBox(height: 12),
                  ReadOnlyBanner(text: l10n.viewerReadOnlyNotice),
                ],
                const SizedBox(height: 24),
                // 칸들이 **뷰포트 안에 들어가게** 배치한다. 스크롤에 기대지
                // 않는다.
                //
                // 예전에는 이 자리가 `SingleChildScrollView`였고, 넘치면
                // 스크롤로 넘기라는 뜻이었다. 데스크톱에서는 휠이 있어
                // 통했지만 **폰에서는 통하지 않았다** — 뷰포트를 입력
                // 위젯이 가득 메워 손가락으로 잡고 끌 비입력 표면이 없었고,
                // 그 결과 날짜 행에 영영 닿지 못했다(iOS QA 결함 4).
                //
                // 그래서 넘치지 않게 만든다. 높이가 모자라면 **설명이
                // 줄어든다** — 아래 [Expanded] 참고. 여러 줄 입력이라
                // 줄어도 쓸 수 있고, 다른 칸들은 줄어들 여지가 없다.
                //
                // `IntrinsicHeight`는 `minHeight`로 깔아 둔 뷰포트 높이와
                // 내용 높이 중 큰 쪽을 Column에 주기 위한 것이다. 이것이
                // 있어야 `Expanded`가 나눌 높이가 정해지고, 동시에 내용이
                // 뷰포트보다 길어지는 극단적인 경우(아주 낮은 창)에는
                // 스크롤로 넘어간다.
                Flexible(
                  child: LayoutBuilder(
                    builder: (context, viewport) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(minHeight: viewport.maxHeight),
                        // **IgnorePointer 하나로 아래 모든 칸(상태·보드
                        // 드롭다운, 날짜 선택기, 반복 설정)을 막는다** —
                        // `RecurrenceField`가 "마감일이 없으면" 막을 때
                        // 쓰는 것과 같은 메커니즘이다(`recurrence_field.dart`
                        // 의 dartdoc 참고). 칸마다 `onTap`/`onChanged`를
                        // 따로 null로 바꾸지 않는 이유: 칸 수만큼 "여기도
                        // 막았나"를 손으로 세야 하고, 하나라도 빠뜨리면
                        // 저장은 못 해도 값은 바뀌는 — 눌렀는데 반응이 없진
                        // 않지만 사실 아무 효과가 없는 — 혼란스러운 중간
                        // 상태가 생긴다. 제목·설명 TextField는 추가로
                        // `enabled: false`를 직접 준다(아래) — 포인터가
                        // 아니라 키보드 포커스로 들어오는 입력까지
                        // 막으려면 그쪽이 필요하다.
                        child: IgnorePointer(
                          ignoring: widget.readOnly,
                          child: IntrinsicHeight(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextField(
                                controller: _titleController,
                                decoration: InputDecoration(
                                  labelText: l10n.taskTitle,
                                  hintText: l10n.enterTaskTitle,
                                ),
                                // readOnly에서는 포커스를 주지 않는다 —
                                // 자동으로 포커스를 받으면 키보드가 그
                                // 즉시 떠서, 위의 IgnorePointer가 막는
                                // "탭으로 들어오는" 편집과 달리 **키보드로
                                // 들어오는** 입력은 막지 못한다. `enabled:
                                // false`가 포커스 자체를 거부하므로 둘을
                                // 함께 쓴다.
                                enabled: !widget.readOnly,
                                autofocus: !widget.readOnly,
                                textInputAction: TextInputAction.next,
                              ),
                              const SizedBox(height: 16),
                              // 남는 높이를 그대로 받는다.
                              //
                              // 예전에는 `maxLines: 10`이었다. 그 값은 자라는
                              // 상한이 아니라 **높이를 10줄로 못 박는다**(Flutter
                              // 문서: "lock the input to the given number of
                              // lines"). 내용이 비어 있어도 270픽셀을 차지했고,
                              // 600짜리 뷰포트에서 그만큼이면 날짜 행이 밀려
                              // 나간다. 화면 크기와 무관하게 고정이라 폰에서만
                              // 터졌다.
                              //
                              // `expands`는 `maxLines`·`minLines`가 모두 null일
                              // 때만 쓸 수 있고, 높이가 정해진 부모를 요구한다 —
                              // 그 부모가 [Expanded]다.
                              Expanded(
                                child: TextField(
                                  controller: _descriptionController,
                                  decoration: InputDecoration(
                                    labelText: l10n.description,
                                    hintText: l10n.enterTaskDescription,
                                    // 칸이 커지면 `InputDecorator`는 라벨을
                                    // 세로 가운데에 둔다. 빈 상자 한복판에
                                    // "설명"이 떠 있게 되므로 위로 맞춘다.
                                    alignLabelWithHint: true,
                                  ),
                                  expands: true,
                                  maxLines: null,
                                  minLines: null,
                                  // 칸이 커져도 글은 위에서 시작해야 한다.
                                  textAlignVertical: TextAlignVertical.top,
                                  textInputAction: TextInputAction.newline,
                                  // 제목 칸과 같은 이유(바로 위 주석).
                                  enabled: !widget.readOnly,
                                ),
                              ),
                              const SizedBox(height: 16),
                              DropdownButtonFormField<TaskStatus>(
                                initialValue: _selectedStatus,
                                // 없으면 선택된 항목 텍스트가 고유 너비를 요구해 320px 폭에서
                                // 42px 넘친다. true면 남은 폭에 맞춰 줄어든다.
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: l10n.status,
                                ),
                                items: TaskStatus.values
                                    .map(
                                      (status) => DropdownMenuItem(
                                        value: status,
                                        child: Text(statusLabel(status, l10n)),
                                      ),
                                    )
                                    .toList(),
                                // null이면 Flutter가 드롭다운 자체를
                                // 비활성으로 그린다 — IgnorePointer와
                                // 별개로, 키보드 포커스로 열어도 반응하지
                                // 않는다.
                                onChanged: widget.readOnly
                                    ? null
                                    : (value) {
                                        if (value != null) {
                                          setState(() {
                                            _selectedStatus = value;
                                          });
                                        }
                                      },
                              ),
                              if (widget.boardOptions.isNotEmpty) ...[
                                const SizedBox(height: 16),
                                DropdownButtonFormField<String>(
                                  initialValue: _selectedBoardId,
                                  // 상태 드롭다운과 같은 320px 오버플로 보정(위 주석 참고).
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                    labelText: l10n.board,
                                  ),
                                  items: widget.boardOptions
                                      .map(
                                        (option) => DropdownMenuItem(
                                          value: option.id,
                                          child: Text(option.name),
                                        ),
                                      )
                                      .toList(),
                                  // 상태 드롭다운과 같은 이유(위 주석).
                                  onChanged: widget.readOnly
                                      ? null
                                      : (value) {
                                          if (value != null) {
                                            setState(() {
                                              _selectedBoardId = value;
                                            });
                                          }
                                        },
                                ),
                              ],
                              const SizedBox(height: 16),
                              // 날짜 행의 가로/세로 분기는 **바깥 빌더의 폭**을
                              // 쓴다. 여기 `LayoutBuilder`를 따로 두면 위의
                              // `IntrinsicHeight`가 그것을 통과하지 못한다
                              // ("LayoutBuilder does not support returning
                              // intrinsic dimensions"). 둘이 재는 폭은 어차피
                              // 같다 — 이 Column은 뷰포트 폭을 그대로 쓴다.
                              Builder(
                                builder: (context) {
                                  final startField = _DateField(
                                    label: l10n.startDate,
                                    value: _startDate,
                                    onTap: () => _pickDate(isStart: true),
                                    onClear: () => setState(() {
                                      _startDate = null;
                                      _dateError = null;
                                    }),
                                  );
                                  final dueField = _DateField(
                                    label: l10n.dueDate,
                                    value: _dueDate,
                                    onTap: () => _pickDate(isStart: false),
                                    onClear: () => setState(() {
                                      _dueDate = null;
                                      _dateError = null;
                                      // 반복도 함께 지운다. RecurrenceField는
                                      // 이 즉시 dueDate==null을 받아 "마감일이
                                      // 필요하다"는 비활성 상태로 돌아가 보여
                                      // 준다 — 화면이 이미 "반복이 불가능하다"
                                      // 고 말하고 있는데 _recurrence만 몰래
                                      // 남아 있으면, 보이는 것과 저장되는
                                      // 것이 어긋난다. 그 상태로 저장하면
                                      // dueDate는 없는데 recurrence는 있는
                                      // 조합이 되고, 전진 엔진은 dueDate만
                                      // 보므로 그 반복은 영원히 멈춘 채 조용히
                                      // 남는다 — 규칙 1이 막으려던 침묵하는
                                      // 실패와 같은 모양이다. 저장을 막거나
                                      // (마감일을 지우는 것은 정당한 조작이라
                                      // 막을 이유가 없다) 읽는 쪽에서 무시하게
                                      // 두는 대신(아무도 안 지키는 규칙이
                                      // 문서에 남아 있다가 마감일을 다시
                                      // 넣으면 불쑥 되살아난다) 여기서 지운다.
                                      _recurrence = null;
                                      _recurrenceUntil = null;
                                    }),
                                    errorText: _dateError,
                                  );
                                  // 반복 칸을 **같은 행의 세 번째 칸**으로
                                  // 둔다. 아래에 새 줄로 추가하면
                                  // `task_dialog_test.dart`의 "낮은 창 높이"
                                  // 회귀가 깨진다 — 거기서 설명 칸은 이미
                                  // 500px 창에서 여유가 정확히 0으로 줄어든
                                  // 상태라(측정으로 확인: 추가 높이는 전부
                                  // 그대로 오버플로가 된다), 고정 높이 줄을
                                  // 하나라도 더 넣으면 그 창 높이에서
                                  // 스크롤이 새로 생긴다. 같은 행에 얹으면
                                  // 행 높이가 늘지 않는다 — 반복을 아직
                                  // 고르지 않은 기본 상태(날짜 없음 또는
                                  // 반복 없음)에서는 이 칸도 다른 두 칸과
                                  // 같은 한 줄짜리 InputDecorator라 행
                                  // 높이가 그대로다. 요일 칩 등 반복을 실제로
                                  // 고른 뒤에 생기는 내용은 이 칸 안에서
                                  // 아래로 자라고, 그 상태는 저 회귀 테스트가
                                  // 건드리지 않는다.
                                  final recurrenceField = RecurrenceField(
                                    recurrence: _recurrence,
                                    dueDate: _dueDate,
                                    onChanged: (r) =>
                                        setState(() => _recurrence = r),
                                    enabled: !widget.readOnly,
                                  );

                                  // 좁은 폭에서 Row로 두면 오버플로가 난다.
                                  if (viewport.maxWidth < kMobileBreakpoint) {
                                    return Column(
                                      children: [
                                        startField,
                                        const SizedBox(height: 16),
                                        dueField,
                                        const SizedBox(height: 16),
                                        recurrenceField,
                                      ],
                                    );
                                  }

                                  return Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: startField),
                                      const SizedBox(width: 16),
                                      Expanded(child: dueField),
                                      const SizedBox(width: 16),
                                      Expanded(child: recurrenceField),
                                    ],
                                  );
                                },
                              ),
                              // 반복을 걸었을 때만 종료일을 보여준다 —
                              // 반복이 없으면 종료일도 의미가 없다. 이
                              // 줄은 반복을 고른 뒤에만 나타나므로 위
                              // "낮은 창 높이" 회귀(기본 상태 = 반복 없음)
                              // 에는 영향이 없다.
                              if (_recurrence != null) ...[
                                const SizedBox(height: 16),
                                _DateField(
                                  label: l10n.recurrenceUntil,
                                  value: _recurrenceUntil,
                                  onTap: _pickRecurrenceUntil,
                                  onClear: () => setState(() {
                                    _recurrenceUntil = null;
                                  }),
                                ),
                              ],
                            ],
                          ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                // Row로 두면 320px 폭에서 15px 넘친다. OverflowBar는 가로로
                // 배치하다 폭이 모자라면 세로로 떨어뜨린다 — 다이얼로그 액션에
                // 쓰라고 있는 위젯이다.
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  overflowAlignment: OverflowBarAlignment.end,
                  spacing: 8,
                  overflowSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      // readOnly에서는 "닫기"다 — "취소"는 되돌릴 편집이
                      // 있다는 뜻인데, 여기서는 애초에 아무것도 바뀌지
                      // 않았다.
                      child: Text(widget.readOnly ? l10n.close : l10n.cancel),
                    ),
                    // 저장 버튼 자체가 없다 — readOnly에서 이 다이얼로그가
                    // 저장을 막는 1차 방어선은 이 버튼의 부재다. _save()의
                    // 가드(위)는 2차 방어선이다.
                    if (!widget.readOnly)
                      FilledButton(
                        onPressed: _save,
                        child: Text(widget.task == null ? l10n.add : l10n.save),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback onClear;
  final String? errorText;

  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
    required this.onClear,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final date = value;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          // IconButton은 기본 48x48이라 모바일 터치 타깃을 만족한다.
          suffixIcon: date == null
              ? Padding(
                  padding: const EdgeInsets.all(12),
                  child: Icon(
                    Icons.calendar_today,
                    size: 18,
                    color: dateAccent(theme.colorScheme),
                  ),
                )
              : IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  tooltip: l10n.clear,
                  onPressed: onClear,
                ),
        ),
        child: Text(
          date == null
              ? l10n.notSet
              : numericDateLabel(
                  date,
                  Localizations.localeOf(context).toLanguageTag(),
                ),
          style: date == null
              ? theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                )
              : theme.textTheme.bodyLarge,
        ),
      ),
    );
  }
}
