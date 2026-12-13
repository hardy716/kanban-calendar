@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _package = 'kanban_board';

/// 공식 구조의 유일한 배선 지점. 아래 규칙 둘이 이 한 경로만 예외로 둔다 —
/// 구현체를 아는 파일과 provider로 그래프를 푸는 파일이 여기 하나여야 한다.
final _wiringPoint = p.join('config', 'dependencies.dart');

/// Firebase SDK는 여기 적힌 디렉터리에서, 그리고 적힌 패키지에서만 import할 수
/// 있다. 명시적 맵이다 — prefix 매치가 아니다. data/ 계열은 넓게 둔다(전송
/// 레이어의 홈그라운드이니 거기서 firebase_auth를 새로 쓰게 돼도 안 터져야
/// 한다). data/ 밖의 예외는 좁힌다 — 예외는 좁아야 하고 규칙의 본령은 넓어도
/// 된다. 옛 shared/error가 한때 세 패키지를 전부 허용했던 구멍이 바로 이 반대
/// 방향이었다: 그 디렉터리에 cloud_firestore를 추가 import해도 통과해버렸다.
const _firebaseAllowedPackages = <String, Set<String>>{
  // SDK를 감싸는 Service의 집 — 초기화(firebase_core)와 두 SDK 전부.
  'data/services': {'cloud_firestore', 'firebase_auth', 'firebase_core'},
  // 스냅샷을 도메인 모델로 옮기는 매퍼 — DocumentSnapshot 타입만 쓴다.
  'data/services/model': {'cloud_firestore'},
  // 세션의 단일 진실 — User/FirebaseAuthException을 읽고 사용자 문서를
  // 쓴다. firebase_core는 넣지 않는다: 초기화는 data/services의 몫이다.
  'data/repositories/auth': {'cloud_firestore', 'firebase_auth'},
  // 태스크 데이터의 단일 진실 — Firestore 쿼리·배치만 쓴다. firebase_auth는
  // 넣지 않는다: 소유자 id는 호출부가 인자로 넘긴다.
  'data/repositories/task': {'cloud_firestore'},
  // 보드 데이터의 단일 진실 — Firestore 쿼리만 쓴다. firebase_auth는 넣지
  // 않는다: 소유자 id는 호출부가 인자로 넘긴다.
  'data/repositories/board': {'cloud_firestore'},
  // 지나간 반복 회차 기록의 단일 진실 — Firestore 쿼리·배치만 쓴다.
  // firebase_auth는 넣지 않는다: 소유자 id는 호출부가 인자로 넘긴다.
  'data/repositories/history': {'cloud_firestore'},
  // 그룹·멤버십 데이터의 단일 진실 — Firestore 쿼리·배치·collectionGroup만
  // 쓴다. firebase_auth는 넣지 않는다: uid는 호출부가 인자로 넘긴다.
  'data/repositories/group': {'cloud_firestore'},
  // Repository 구현들이 함께 쓰는 조각들의 집. FirebaseException의 .code를
  // 읽어 AppError로 분류하는 firebase_app_error.dart와, 재시도 정책인
  // retry.dart가 있다. 이 둘은 한동안 `data/repositories/` 바로 아래
  // 느슨하게 놓여 있었는데, 그 자리는 아래 `_repositoryOf` 분류기가
  // Repository로 오분류하지 않도록 따로 막아야 하는 자리다 —
  // compass_app은 `repositories/` 아래에 하위 디렉터리만 둔다. 타입 매칭만 하므로
  // Firestore/Auth 호출은 필요 없다 — firebase_core만 허용한다.
  //
  // 이 예외는 한동안 `utils`에 있었다. 분류기가 `utils/app_error.dart`에
  // 살았기 때문인데, 그 자리를 고른 이유는 `toAppError`를 부르는 곳이
  // ui/ 열여섯 군데여서였다 — data/로 내리면 그 열여섯이 data/를
  // import하게 되니 어쩔 수 없다고 봤다. 그 전제가 틀렸다. ui/가 분류를
  // 부를 이유가 애초에 없었다: Repository의 catch 블록이 분류해서 넘기면
  // 화면은 문구로 바꾸기만 하면 된다. 그렇게 고치고 나니 예외가 제자리로
  // 왔고, 덤으로 열여섯 군데가 버리던 스택트레이스도 살아났다.
  'data/repositories/shared': {'firebase_core'},
};

final _firebasePackagePattern = RegExp(
  r"""^\s*import\s+['"]package:(cloud_firestore|firebase_auth|firebase_core)/""",
  multiLine: true,
);

final _flutterImportPattern = RegExp(
  r"""^\s*import\s+['"]package:flutter/""",
  multiLine: true,
);

final _providerImportPattern = RegExp(
  r"""^\s*import\s+['"]package:provider/""",
  multiLine: true,
);

/// 구현체 이름의 꼬리. 저장소 종류마다 하나씩이다.
///
/// `Firebase`만 있던 자리에 `Local`이 붙었고(테마 설정은 계정이 아니라
/// 기기에 묶여 `SettingsRepositoryLocal`이 로컬 저장소에 쓴다), 그 뒤
/// `Memory`가 붙었다(데모 빌드의 `*RepositoryMemory`). 꼬리를 늘리지 않으면
/// 새 구현체는 아래 규칙의 **눈에 보이지 않는다**: 위반이 0이라 그대로
/// 통과하면서, 실제로는 아무나 그 구현체를 import해도 막지 못한다.
const _repositoryImplKinds = {'Firebase', 'Local', 'Memory'};

/// `XRepositoryFirebase`·`XRepositoryLocal` 꼴의 **구현체 이름**. 생성자
/// 호출이든 타입 표기든 이름을 적는 순간 그 파일은 구현을 알게 된다.
final _repositoryImplPattern =
    RegExp(r'\b[A-Z]\w*Repository(' + _repositoryImplKinds.join('|') + r')\b');

/// 구현체 파일의 이름 규약. `data/repositories/<slice>/` 아래에 산다.
final _repositoryImplSuffixes = {
  for (final kind in _repositoryImplKinds) '_repository_${kind.toLowerCase()}.dart',
};

/// Every import/export target in [file], as a path relative to `lib/`.
/// Returns null entries for targets outside this package (pub deps), which
/// callers skip.
Iterable<String?> _localTargets(File file) {
  final libDir = p.join(Directory.current.path, 'lib');
  final fileDir = p.dirname(file.path);
  final pattern = RegExp(
    r"""^\s*(?:import|export)\s+['"]([^'"]+)['"]""",
    multiLine: true,
  );

  return pattern.allMatches(file.readAsStringSync()).map((m) {
    final uri = m.group(1)!;
    if (uri.startsWith('package:$_package/')) {
      return uri.substring('package:$_package/'.length);
    }
    if (uri.startsWith('package:') || uri.startsWith('dart:')) return null;
    // Relative import: resolve against the importing file, then relativize
    // to lib/. Escapes out of lib/ come back with a leading '..'.
    return p.relative(p.normalize(p.join(fileDir, uri)), from: libDir);
  });
}

bool _isGenerated(String libRelative) {
  if (libRelative.endsWith('.g.dart')) return true;
  if (libRelative.endsWith('.freezed.dart')) return true;
  // flutter_gen의 산출물(assets.gen.dart·colors.gen.dart·fonts.gen.dart).
  // 옛 `shared/gen` 디렉터리 예외를 이것으로 바꿨다 — 그 디렉터리는
  // 사라졌고 파일들은 `ui/core/themes/`로 옮겨갔으므로, 위치가 아니라
  // 이름으로 거르는 쪽이 다음 이동에도 버틴다.
  if (libRelative.endsWith('.gen.dart')) return true;
  // `flutter gen-l10n`의 산출물. 이름으로 거를 수 없다 —
  // `app_localizations.dart`는 손으로 쓴 파일과 구별되지 않는다. 디렉터리
  // 전체가 생성물이고 `l10n.yaml`의 `output-dir`가 그 자리를 정한다.
  if (p.isWithin(p.join('ui', 'core', 'localization', 'generated'),
      libRelative)) {
    return true;
  }
  if (p.equals(libRelative, p.join('data', 'services', 'firebase_options.dart'))) {
    return true;
  }
  return false;
}

List<File> _dartFilesUnder(String dir) {
  final root = Directory(dir);
  if (!root.existsSync()) return const [];
  final libDir = p.join(Directory.current.path, dir);
  return root
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .where((f) => !_isGenerated(p.relative(f.path, from: libDir)))
      .toList();
}

/// [libRelative]이 [dir] 아래에 있는지. `data`와 `data_old`를 혼동하는
/// prefix 비교 대신 경로 경계를 본다.
bool _isUnder(String libRelative, String dir) => p.isWithin(dir, libRelative);

/// 화면 단위들이 **가져다 써도 되는** 단위.
///
/// 라우트가 없는 UI 단위라는 점이 공통이다. compass_app의 `ui/auth/logout/`이
/// 같은 모양이다 — 라우트가 아니면서 자기 `view_models/`·`widgets/`를 갖고,
/// `ui/home/widgets/home_title.dart`가 그 버튼을 직접 import한다. 다만
/// compass는 화면 격리 자체를 강제하지 않는다(피처끼리 자유롭게 import한다).
/// 우리는 기본을 막고 **여기 적힌 것만** 연다.
///
/// - `core` — 어느 화면이든 쓰는 공유 위젯·테마의 집. 성격이 **범용**인
///   것들이다(compass의 `ui/core/ui/`도 같은 기준이라, 소비자가 하나뿐인
///   `back_button.dart`·`custom_checkbox.dart`도 거기 둔다).
/// - `account` — 로그아웃·비밀번호 변경·탈퇴. AppBar에서 공유되지만 **자기
///   ViewModel을 갖는** 기능이다. `core`에 밀어 넣으면 한 기능의 위젯과
///   ViewModel이 `core/ui`와 `core/view_models`로 흩어져 "같이 바뀌는 것이
///   같이 있다"를 잃는다(실제로 그 상태였고 `core`가 ui의 43%까지 불었다).
///
///   **compass는 여기를 `ui/auth/`라 부르고 그 아래에 `login/`과 `logout/`을
///   둔다. 우리가 `account`로 가른 이유는 둘이다.**
///
///   하나, 담는 것이 다르다. compass의 `auth`에는 로그인과 로그아웃뿐이라
///   전부 인증이다. 우리 것에는 비밀번호 변경과 **탈퇴**가 있고, 탈퇴는
///   `AuthRepository`뿐 아니라 `BoardRepository`·`TaskRepository`까지 쓴다
///   (사용자의 보드와 태스크를 먼저 지운다). 그것을 `auth`라 부르면 이름이
///   거짓말을 한다 — 인증이 아니라 계정 관리다.
///
///   둘, 중첩하면 **이 규칙의 눈이 나빠진다.** [_uiFeatureOf]는 `ui/` 바로
///   아래 첫 디렉터리를 단위로 보므로, compass처럼 `ui/auth/login/`과
///   `ui/auth/logout/`을 두면 둘 다 `auth` **한 단위**가 된다. 그러면
///   로그인 화면과 계정 위젯이 서로를 마음대로 import해도 격리 검사가
///   아무 말도 하지 않는다. 지금처럼 `login`(라우트 있는 화면)과
///   `account`(라우트 없는 공유 단위)로 나란히 두면 그 선이 규칙에 보인다.
/// - `settings` — 테마·언어. 네 화면의 AppBar가 쓰지만 **자기 ViewModel
///   둘**(`ThemeViewModel`·`LocaleViewModel`)을 갖고, 그 둘은 설정을
///   `SettingsRepository`로 영속한다. 한때 이 기능이 네 군데에 흩어져
///   있었다 — ViewModel은 `core/themes`와 `core/localization`에, 위젯은
///   `core/ui`에. `core/themes/`는 그 외에는 전부 테마 **데이터**(ThemeData·
///   색·폰트)이고 `core/localization/`은 ARB와 생성물이라, 저장소를 물고
///   상태를 들고 있는 `ChangeNotifier`가 그 옆에 있으면 디렉터리가 무엇을
///   담는 곳인지 흐려진다. 번역 데이터와 테마 데이터는 `core`에 남았다.
/// - `task` — 칸반과 달력이 함께 쓰는 태스크 편집 창. ViewModel은 없고
///   위젯 하나지만 **범용이 아니다**: 399줄짜리 도메인 폼이라 `core`의
///   `breakpoints.dart`·`status_banner.dart` 옆에 두면 그 디렉터리가
///   "범용"이라는 뜻을 잃는다. 반대로 어느 한 화면에 넣으면 다른 화면이
///   그 화면을 import하게 되어 둘이 한 덩어리가 된다.
///
/// `TaskStatus`의 색·아이콘·문구(`status_label.dart` 등)는 `task`로 따라가지
/// **않는다.** 그것들은 "도메인 값 -> 표현" 매핑이고, compass도 같은 모양의
/// `date_format_start_end.dart`를 `ui/core/ui/`에 둔다.
///
/// - `group` — 지금 보고 있는 그룹(`GroupViewModel`, Plan 03 Task 8)과
///   그것을 고르는 드롭다운(Task 9). `settings`와 같은 이유로 여기 있다 —
///   자기 ViewModel을 갖는 **앱 전역** 상태라 보드 목록이 당장 쓰고, go_router의
///   형제 라우트들이 나중에(칸반·달력의 viewer 게이팅, Task 13) 같은
///   인스턴스를 읽어야 한다. 한 라우트에만 묶으면 그 라우트가 조립
///   지점이 아닌데도 다른 화면이 끌어다 써야 하는 상황이 생긴다.
///
/// **이 목록을 늘리는 것은 결정이다.** 늘릴 때마다 화면 격리가 그만큼
/// 느슨해진다. 아래 비공허성 가드가 "적힌 이름이 실제로 존재하는지"까지
/// 보므로, 쓰지 않는 예외가 조용히 쌓이지는 않는다.
const _sharedUiUnits = {'core', 'account', 'settings', 'task', 'group'};

/// 'ui/calendar/widgets/x.dart' -> 'calendar'; ui/ 아래가 아니면 null.
///
/// 화면 단위는 반드시 **디렉터리**여야 한다. `ui/` 바로 아래 놓인 느슨한
/// `.dart` 파일이 자기 파일명을 화면 이름으로 오분류시키면, 그 파일의
/// import 줄이 존재하지 않는 화면간 간선으로 둔갑해 격리 검사를 오염시킨다.
/// 옛 `_featureOf`·`_pageOf`가 `features/index.dart` 때문에 배운 교훈이고,
/// 레이어가 바뀌어도 그 함정은 그대로다.
///
/// `'core'`도 그냥 돌려준다 — 공유 UI라는 사실은 호출부가 안다. 여기서
/// null로 지워버리면 `ui/core/`가 피처를 import하는 반대 방향 위반을
/// 규칙이 못 보게 된다.
String? _uiFeatureOf(String libRelative) {
  final parts = p.split(libRelative);
  if (parts.length < 2 || parts.first != 'ui') return null;
  if (parts[1].endsWith('.dart')) return null;
  return parts[1];
}

/// Repository가 아니면서 `data/repositories/` 아래에 사는 디렉터리.
///
/// 구현들이 함께 쓰는 조각(오류 분류기·재시도 정책)의 집이다. 데이터의
/// 단일 진실이 아니므로 "Repository들은 서로를 모른다" 규칙의 **대상이 아니다**
/// — 여기를 Repository로 세면 모든 구현이 서로를 아는 것처럼 보인다.
///
/// 이 목록을 늘릴 때는 멈춰서 생각해라. 여기 들어간 디렉터리는 그 규칙의
/// 감시를 벗어난다.
const _nonRepositoryDirs = {'shared'};

/// 'data/repositories/task/task_repository.dart' -> 'task'; 아니면 null.
///
/// [_uiFeatureOf]와 같은 이유로 Repository도 반드시 **디렉터리**여야 한다.
/// `data/repositories/` 바로 아래 느슨한 파일을 Repository로 오분류하면,
/// 두 Repository가 그 파일을 경유해 서로를 아는 간선이 규칙을 통과한다.
String? _repositoryOf(String libRelative) {
  final parts = p.split(libRelative);
  if (parts.length < 3) return null;
  if (parts[0] != 'data' || parts[1] != 'repositories') return null;
  if (parts[2].endsWith('.dart')) return null;
  if (_nonRepositoryDirs.contains(parts[2])) return null;
  return parts[2];
}

/// [source]에서 주석을 지운 사본. 식별자 텍스트 선택자는 주석 안의 언급까지
/// 세므로(dartdoc에 `AuthRepositoryFirebase`를 적어둔 자리가 실제로 있다)
/// 세기 전에 떼어낸다. 문자열 리터럴 안의 `//`까지 주석으로 보는 과잉
/// 제거지만, 이 방향의 오차는 실제 호출을 놓치는 쪽이 아니라 더 지우는
/// 쪽이다.
String _withoutComments(String source) => source
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAll(RegExp(r'//[^\n]*'), '');

/// [start]에서 로컬 import 간선을 따라 **닿는 파일 전부**를 보고, [pattern]에
/// 걸린 경로를 사람이 읽을 수 있는 꼴로 돌려준다.
///
/// 직접 import만 보는 검사는 한 파일만 끼면 우회된다. 이 레포가 그것을 실제로
/// 겪었다 — 그 사연은 아래 `domain/`은 Flutter를 모른다 규칙의 dartdoc에 있다.
List<String> _transitiveHits(
  String start,
  Map<String, File> byPath,
  RegExp pattern,
) {
  final hits = <String>[];
  final seen = <String>{start};
  final queue = <String>[start];

  while (queue.isNotEmpty) {
    final current = queue.removeLast();
    final file = byPath[current];
    if (file == null) continue; // 생성 파일 등 수집 대상 밖

    if (pattern.hasMatch(file.readAsStringSync())) {
      hits.add(
        current == start ? '$start (직접 import)' : '$start -> ... -> $current',
      );
    }

    for (final target in _localTargets(file)) {
      if (target == null) continue;
      if (seen.add(target)) queue.add(target);
    }
  }

  return hits;
}

void main() {
  final libFiles = _dartFilesUnder('lib');
  final libDir = p.join(Directory.current.path, 'lib');

  /// lib/ 상대 경로 -> File. 모든 규칙이 이 한 벌을 쓴다.
  final byPath = {
    for (final file in libFiles) p.relative(file.path, from: libDir): file,
  };
  final selves = byPath.keys.toList()..sort();

  test('lib/ is non-empty (guards against a silently vacuous suite)', () {
    expect(libFiles, isNotEmpty);
  });

  /// 규칙이 **조용히** 약해지는 것을 막는다.
  ///
  /// 아래 규칙들은 최상위 레이어 이름으로 파일을 분류해 검사한다. 코드가 그
  /// 바깥으로 옮겨가면 규칙이 그 파일을 보지 못하는데, 위반이 0이라 그대로
  /// **통과해버린다** — 이 파일이 다른 규칙에서 막으려는 바로 그 공허한
  /// 초록이 테스트 자신에게 일어난다. Clean FSD에서 공식 구조로 넘어오며
  /// 여섯 규칙이 정확히 그렇게 죽었고, 그래서 그 전부를 이번에 다시 썼다.
  ///
  /// 레이어가 늘어나는 것 자체를 실패로 만들어, 레이어를 추가할 때 그걸
  /// 검사하는 규칙도 같이 추가하도록 강제한다.
  ///
  /// 지금은 여섯 레이어 전부가 적어도 하나의 방향 규칙에 걸린다:
  /// `config/`는 배선 독점 규칙의 유일한 허용 지점으로, `data/`는 Service
  /// 격리·Repository 상호 격리·Firebase 허용 목록으로, `domain/`은 바깥
  /// 금지와 Flutter/Firebase 전이 금지로, `routing/`은 `ui/` 화면 격리의
  /// 바깥쪽 호출부로(라우터만 모든 ViewModel을 만든다), `ui/`는 Service
  /// 금지·화면 격리·Repository 직접 보유 금지로, `utils/`는 바닥 레이어
  /// 규칙으로.
  test('lib/ 최상위 레이어가 알려진 집합을 벗어나지 않는다', () {
    const known = {
      // 공식 아키텍처 레이어. 지금 lib/에 있는 전부다.
      'config',
      'data',
      'domain',
      'routing',
      'ui',
      'utils',
    };

    final actual = Directory(libDir)
        .listSync()
        .whereType<Directory>()
        .map((entry) => p.basename(entry.path))
        .toSet();

    expect(
      actual.difference(known),
      isEmpty,
      reason: '새 레이어가 생겼다. 위 목록에 추가하고, 그 레이어를 검사하는 '
          '규칙도 같이 추가해라 — 규칙 없이 목록에만 넣으면 그 레이어는 '
          '아무 검사도 받지 않는다.',
    );
  });

  /// 테스트 트리가 소스 트리를 따라가지 못하면, 다음 사람은 `lib/`에 없는
  /// 이름의 폴더에서 테스트를 찾게 된다.
  ///
  /// 실제로 그렇게 됐었다. Clean FSD에서 공식 구조로 넘어오며 `lib/`의
  /// `features/`·`pages/`·`shared/`·`app/`은 사라졌는데 `test/` 아래에는
  /// 넉 달치 그 이름이 그대로 남아, 달력 위젯 테스트가 `test/features/`와
  /// `test/pages/`와 `test/ui/` 세 곳에 흩어져 있었다. 같은 위젯의 테스트를
  /// 고치려는 사람이 세 곳을 다 뒤져야 했다는 뜻이다.
  ///
  /// 양방향으로 강제하지는 않는다 — 레이어에 테스트가 아직 없을 수는 있다.
  /// 막는 것은 반대쪽, 즉 `lib/`에 대응이 없는 이름이 생기는 것이다.
  /// `lib/`의 모든 파일이 진입점에서 **닿을 수 있어야** 한다.
  ///
  /// 이 규칙이 없는 동안 죽은 파일 둘이 남아 있었다.
  /// `ui/core/ui/extensions.dart`는 쓰지 않는 API 타임아웃 헬퍼였고(이 앱엔
  /// API 레이어가 없다), `ui/core/themes/texts.dart`는 140줄짜리 타이포그래피
  /// 토큰 묶음이었는데 앱은 `theme.textTheme`을 쓴다.
  ///
  /// 쓰이지 않는 파일이 그냥 낭비인 것만은 아니다. `texts.dart`는 **경쟁하는
  /// 체계**였다 — 다음 사람이 `AppTexts.b5`를 쓰기 시작하면 타이포그래피가
  /// 두 벌로 갈라지고, 그때는 어느 쪽이 맞는지 아무도 말해주지 않는다.
  /// 분석기는 이것을 잡지 못한다(공개 선언은 "밖에서 쓸 수도 있다"고 보므로
  /// unused 경고가 뜨지 않는다).
  ///
  /// 진입점 둘에서 `import`·`export`·`part`를 따라간다. 생성 파일도 예외로
  /// 두지 않는다 — `part`로 매달린 것들은 본체를 타고 자연히 닿고, 닿지
  /// 않는 생성물이 있다면 그것이야말로 본체가 사라졌다는 신호다.
  test('lib/의 모든 파일이 진입점에서 닿는다', () {
    final entryPoints = Directory(libDir)
        .listSync()
        .whereType<File>()
        .map((f) => p.relative(f.path, from: libDir))
        .where((f) => f.endsWith('.dart'))
        .toList();

    expect(
      entryPoints,
      containsAll(<String>['main.dart', 'main_demo.dart']),
      reason: '진입점을 찾지 못했다 — 탐색의 출발점이 비면 이 규칙은 모든 '
          '파일을 도달 불가로 신고하거나(또는 그 반대로) 쓸모가 없다.',
    );

    final reachable = <String>{...entryPoints};
    final queue = <String>[...entryPoints];

    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      final file = byPath[current];
      if (file == null) continue; // 생성 파일 등 수집 대상 밖

      for (final target in _localTargets(file)) {
        // pub 의존성(null)과 lib/ 밖으로 나간 경로('..')는 따라가지 않는다.
        if (target == null || target.startsWith('..')) continue;
        if (reachable.add(target)) queue.add(target);
      }
    }

    final unreachable = selves.where((f) => !reachable.contains(f)).toList()
      ..sort();

    expect(
      unreachable,
      isEmpty,
      reason: 'lib/ 안에 진입점에서 닿지 않는 파일이 있다. 지우거나, '
          '쓰이게 하거나, 왜 남겨두는지 적어라. 분석기는 이것을 잡지 '
          '못한다:\n${unreachable.join('\n')}',
    );
  });

  test('test/ 최상위가 lib/ 최상위를 벗어나지 않는다', () {
    // 소스 레이어가 아니면서 허용되는 이름들. 둘 다 `lib/`에 대응을 둘
    // 수 없는 것이고, 그래서 **열거한다** — 목록이 아니라 규칙을 느슨하게
    // 하면(예: 접두사 검사) 사라진 레이어의 잔해도 함께 통과한다.
    //
    // - `architecture`: 이 파일 자신의 집이다.
    // - `helpers`: 여러 레이어의 테스트가 함께 쓰는 배선. 지금은
    //   `localized.dart` 하나이고, 위젯 테스트가 `MaterialApp`에 넣어야 하는
    //   로컬라이제이션 delegate 묶음을 들고 있다. 한 레이어 아래로
    //   내리면(예: `test/ui/core/`) `test/routing/`이 상대 경로로 그 위를
    //   거슬러 올라가 import해야 한다.
    const testOnly = {'architecture', 'helpers'};

    final libLayers = Directory(libDir)
        .listSync()
        .whereType<Directory>()
        .map((entry) => p.basename(entry.path))
        .toSet();

    final testDir = Directory(p.join(Directory.current.path, 'test'));
    final testLayers = testDir
        .listSync()
        .whereType<Directory>()
        .map((entry) => p.basename(entry.path))
        .toSet();

    expect(
      testLayers,
      isNotEmpty,
      reason: 'test/ 아래에서 디렉터리를 하나도 찾지 못했다 — 입력 집합이 '
          '비어서 이 규칙은 아무것도 지키지 않는다.',
    );
    expect(
      libLayers,
      isNotEmpty,
      reason: 'lib/ 아래에서 디렉터리를 하나도 찾지 못했다 — 비교 대상이 '
          '비어서 이 규칙은 모든 이름을 통과시킨다.',
    );

    expect(
      testLayers.difference(libLayers).difference(testOnly),
      isEmpty,
      reason: 'test/ 아래에 lib/에 대응이 없는 최상위 디렉터리가 있다. '
          '테스트는 대상 파일과 같은 경로에 두거나, 레이어를 lib/에도 '
          '만들어라. 이름만 남은 폴더는 다음 사람에게 없는 구조를 '
          '가리킨다.',
    );
  });

  // 아래 두 "분류기 자체" 테스트는 파일을 스캔하지 않는다 — 하드코딩된
  // 문자열에 대한 단위 테스트라 공허하게 초록이 되지 않는다. 옛 `_featureOf`·
  // `_pageOf`의 자리를 그대로 이어받았다: 분류 대상(`features/`·`pages/`)이
  // 사라져 그 둘은 지웠지만, "느슨한 파일을 단위로 오분류하면 가짜 간선이
  // 생긴다"는 함정은 레이어가 바뀌어도 남으므로 새 분류기에 같은 테스트를
  // 붙인다.
  test('분류기 자체 — ui/ 바로 아래 느슨한 .dart 파일은 화면 단위가 아니다', () {
    const cases = <String, String?>{
      'ui/kanban/widgets/kanban_screen.dart': 'kanban',
      'ui/kanban/view_models/kanban_viewmodel.dart': 'kanban',
      'ui/calendar/widgets/board_filter_bar.dart': 'calendar',
      'ui/core/ui/error_indicator.dart': 'core', // core도 단위로 본다
      'ui/account/widgets/logout_button.dart': 'account',
      'ui/index.dart': null, // 느슨한 파일 — 화면 단위가 아니다
      'routing/router.dart': null, // ui/ 아래가 아니다
      'utils/result.dart': null,
    };

    cases.forEach((path, expected) {
      expect(_uiFeatureOf(path), expected, reason: path);
    });
  });

  test('분류기 자체 — data/repositories/ 바로 아래 느슨한 .dart 파일은 '
      'Repository가 아니다', () {
    const cases = <String, String?>{
      'data/repositories/task/task_repository.dart': 'task',
      'data/repositories/task/task_repository_firebase.dart': 'task',
      'data/repositories/auth/auth_repository.dart': 'auth',
      'data/repositories/index.dart': null, // 느슨한 파일 — Repository가 아니다
      'data/services/firestore_service.dart': null, // repositories/ 아래가 아니다
      'domain/models/task/task.dart': null,
    };

    cases.forEach((path, expected) {
      expect(_repositoryOf(path), expected, reason: path);
    });
  });

  /// `shared/`는 Repository가 아니다 — 구현들이 함께 쓰는 조각의 집이다.
  /// 여기를 Repository로 세면 모든 구현이 서로를 아는 것처럼 보여, 바로 위
  /// 규칙이 통째로 빨개진다(실제로 파일을 옮기며 그렇게 됐다).
  test('분류기 자체 — data/repositories/shared/는 Repository가 아니다', () {
    expect(
      _repositoryOf(p.join('data', 'repositories', 'shared', 'retry.dart')),
      isNull,
    );
    expect(
      _repositoryOf(
          p.join('data', 'repositories', 'shared', 'firebase_app_error.dart')),
      isNull,
    );
    // 진짜 Repository는 여전히 분류된다 — 비공허성 가드다.
    expect(
      _repositoryOf(p.join('data', 'repositories', 'task', 'x.dart')),
      'task',
    );
    // 목록에 적힌 이름이 실제로 존재해야 한다. 가리키는 곳 없는 예외는
    // 다음 사람에게 "여기는 검사 대상이 아니다"라고 거짓으로 말한다.
    for (final dir in _nonRepositoryDirs) {
      expect(
        Directory(p.join(Directory.current.path, 'lib', 'data', 'repositories', dir))
            .existsSync(),
        isTrue,
        reason: '_nonRepositoryDirs의 "$dir"가 실제로 없다',
      );
    }
  });

  /// ViewModel이 말을 거는 상대는 Repository다 — SDK 래퍼가 아니다.
  ///
  /// 공식 가이드의 레이어 경계가 여기다. Service는 SDK의 모양(Firestore
  /// 스냅샷·`QuerySnapshot`)을 그대로 들고 있고, Repository가 그것을 도메인
  /// 모델로 바꾼다. ui/가 Service를 직접 집으면 그 변환이 화면으로 올라오고,
  /// Firestore를 다른 것으로 바꿀 때 바뀌는 자리가 Repository 한 곳이 아니게
  /// 된다.
  ///
  /// Riverpod 시절 이 자리에 있던 규칙은 `pages/`와 `app/`이 `.notifier`를
  /// 잡지 못하게 하는 것이었다 — "정해진 표면 너머로 손을 뻗지 말라"는 같은
  /// 금지다. Riverpod과 함께 `.notifier`라는 표면이 사라졌으므로, 같은 금지를
  /// 공식 구조의 표면(Repository)으로 다시 적는다.
  test('ui/는 data/services/를 import하지 않는다', () {
    final violations = <String>[];
    // 선택자가 조용히 아무것도 고르지 않게 되는 것을 막는다 — 위반이 0이어도
    // 통과하는 규칙이라 입력 집합이 비면 공허하게 초록이 된다.
    final scanned = <String>[];

    for (final self in selves) {
      if (!_isUnder(self, 'ui')) continue;
      scanned.add(self);

      for (final target in _localTargets(byPath[self]!)) {
        if (target == null) continue;
        if (_isUnder(target, p.join('data', 'services'))) {
          violations.add('$self -> $target');
        }
      }
    }

    expect(
      violations,
      isEmpty,
      reason: 'ui/는 Repository까지만 안다 — Service는 data/의 내부다:\n'
          '${violations.join('\n')}',
    );
    expect(
      scanned,
      isNotEmpty,
      reason: 'lib/ui/ 아래에서 아무 파일도 스캔되지 않았다 — 입력 집합이 '
          '비어서 이 규칙은 아무것도 지키지 않는다.',
    );
    // 금지 대상이 존재한다는 증거. data/services/가 비면 이 규칙은 위반될
    // 수조차 없고, 그 사실을 아무도 모르게 된다.
    expect(
      _dartFilesUnder(p.join('lib', 'data', 'services')),
      isNotEmpty,
      reason: 'lib/data/services/가 비었다 — 금지할 대상이 없어 이 규칙은 '
          '위반될 수조차 없다. Service가 정말 사라졌다면 이 규칙을 '
          '의도적으로 지워라.',
    );
  });

  /// 도메인은 바깥을 모른다.
  ///
  /// 허용 목록으로 적는다 — 금지 목록은 레이어가 하나 생기면 조용히 뚫린다.
  /// 도메인이 아는 것은 셋뿐이다: 자기 자신, `utils/`(Result·날짜 산술 같은
  /// 순수 도구), 그리고 `data/repositories/`의 **추상** 타입이다. 마지막
  /// 하나가 공식 가이드의 UseCase가 서는 자리다 —
  /// `DeleteBoardWithTasksUseCase`가 `BoardRepository`·`TaskRepository`를
  /// 받는 것이 바로 그것이고, 구현체(`XRepositoryFirebase`)를 받지 못하게
  /// 하는 것은 아래 배선 독점 규칙의 몫이다.
  ///
  /// Clean FSD의 `features/ never depends on pages/ or app/`가 지키던
  /// "아래 레이어는 위 레이어를 모른다"를 공식 레이어 이름으로 다시 적은
  /// 것이다. 그쪽은 `pages/`·`app/`만 금지해서 `shared/`는 못 봤는데,
  /// 허용 목록은 그 종류의 누락이 생기지 않는다.
  test('domain/은 바깥 레이어를 import하지 않는다', () {
    final violations = <String>[];
    final scanned = <String>[];

    for (final self in selves) {
      if (!_isUnder(self, 'domain')) continue;
      scanned.add(self);

      for (final target in _localTargets(byPath[self]!)) {
        if (target == null) continue;
        final allowed = _isUnder(target, 'domain') ||
            _isUnder(target, 'utils') ||
            _isUnder(target, p.join('data', 'repositories'));
        if (!allowed) violations.add('$self -> $target');
      }
    }

    expect(
      violations,
      isEmpty,
      reason: 'domain/은 domain/·utils/·data/repositories/만 안다 — ui/·'
          'routing/·config/·data/services/는 모두 도메인보다 바깥이다:\n'
          '${violations.join('\n')}',
    );
    expect(
      scanned,
      isNotEmpty,
      reason: 'lib/domain/ 아래에서 아무 파일도 스캔되지 않았다 — 입력 집합이 '
          '비어서 이 규칙은 아무것도 지키지 않는다.',
    );
  });

  /// "Repositories should never be aware of each other." — 공식 가이드의
  /// 명문 규칙이다.
  ///
  /// Repository 둘을 걸쳐야 하는 동작의 자리는 UseCase다. 이 레포에
  /// `DeleteBoardWithTasksUseCase`가 존재하는 이유가 그것이다 — 보드를
  /// 지우려면 태스크를 먼저 지워야 하는데, 그 순서를 `BoardRepository`
  /// 안에 적으면 보드 Repository가 태스크 스키마를 알게 되고 두 Repository가
  /// 한 덩어리가 된다.
  test('Repository들은 서로를 모른다', () {
    final violations = <String>[];
    final scanned = <String>[];
    final repositories = <String>{};

    for (final self in selves) {
      final owner = _repositoryOf(self);
      if (owner == null) continue;
      scanned.add(self);
      repositories.add(owner);

      for (final target in _localTargets(byPath[self]!)) {
        if (target == null) continue;
        final other = _repositoryOf(target);
        if (other == null || other == owner) continue;
        violations.add('$self -> $target (Repository $owner -> $other)');
      }
    }

    expect(
      violations,
      isEmpty,
      reason: 'Repository는 서로를 몰라야 한다 — 둘을 걸치는 동작은 UseCase에 '
          '둬라(DeleteBoardWithTasksUseCase가 그 예다):\n'
          '${violations.join('\n')}',
    );
    expect(
      scanned,
      isNotEmpty,
      reason: 'lib/data/repositories/<slice>/ 아래에서 아무 파일도 스캔되지 '
          '않았다 — 입력 집합이 비어서 이 규칙은 아무것도 지키지 않는다.',
    );
    // Repository가 하나뿐이면 "서로"가 없어 위반이 불가능하다. 위반 0이
    // 규칙의 성과인지 입력의 빈곤인지 구분하기 위한 가드다.
    expect(
      repositories.length,
      greaterThanOrEqualTo(2),
      reason: 'Repository 디렉터리가 둘 미만이다(${repositories.toList()..sort()}) '
          '— 상호 격리가 위반될 수조차 없다.',
    );
  });

  /// 화면 단위는 서로를 모른다.
  ///
  /// `ui/<화면>/`은 자기 자신과 `ui/core/`만 import한다. 두 방향을 한꺼번에
  /// 막는다:
  ///
  /// - **View ↔ ViewModel은 1:1이다.** 다른 화면의 `view_models/`를 끌어오면
  ///   그 ViewModel의 생명주기를 두 화면이 나눠 갖는다 — 이 레포의 화면들은
  ///   Firestore 스트림을 구독하는 ViewModel을 `dispose`에서 직접 끊으므로
  ///   (`BoardListScreen`·`KanbanScreen`), 소유자가 둘이 되는 순간 끊긴
  ///   구독을 다른 화면이 계속 쓰거나 아무도 안 끊는다.
  /// - **다른 화면의 `widgets/`도 끌어오지 않는다.** Clean FSD의 `a page
  ///   imports only its own widgets/`가 지키던 것이고, 끌어오면 두 라우트가
  ///   조용히 한 덩어리가 된다. 화면들이 공유해야 하는 위젯의 집은
  ///   `ui/core/`다.
  ///
  /// `core`를 단위로 취급하는 덕에 반대 방향도 같은 식 하나로 막힌다:
  /// `f == 'core'`일 때 허용되는 `g`는 `core` 뿐이므로, 공유 UI가 특정 화면을
  /// 아는 것도 위반이다.
  ///
  /// ViewModel을 만드는 자리는 `routing/router.dart`다 — `ui/` 밖이라 이
  /// 규칙에 걸리지 않는다. 그것이 의도다: 조립은 바깥에서 한다.
  test('ui/의 화면 단위는 서로를 모른다 (View ↔ ViewModel은 1:1)', () {
    final violations = <String>[];
    // 통과해야 하는 간선을 실제로 봤다는 증거. 셋 전부 필요하다 — 위반 0이
    // 선택자가 아무것도 못 고른 결과일 수 있다.
    final sameUnitEdges = <String>[];
    final ownViewModelEdges = <String>[];
    final units = <String>{};

    for (final self in selves) {
      final owner = _uiFeatureOf(self);
      if (owner == null) continue;
      units.add(owner);

      for (final target in _localTargets(byPath[self]!)) {
        if (target == null) continue;
        final other = _uiFeatureOf(target);
        if (other == null) continue;

        if (other == owner) {
          sameUnitEdges.add('$self -> $target');
          if (_isUnder(self, p.join('ui', owner, 'widgets')) &&
              _isUnder(target, p.join('ui', owner, 'view_models'))) {
            ownViewModelEdges.add('$self -> $target');
          }
          continue;
        }
        if (_sharedUiUnits.contains(other)) continue;

        violations.add('$self -> $target (화면 $owner -> $other)');
      }
    }

    expect(
      violations,
      isEmpty,
      reason: 'ui/<화면>/은 자기 자신과 ui/core/만 안다 — 다른 화면의 '
          'view_models/나 widgets/를 끌어오면 두 라우트가 한 덩어리가 된다. '
          '공유할 것은 ui/core/로 올려라:\n${violations.join('\n')}',
    );
    expect(
      units.length,
      greaterThanOrEqualTo(2),
      reason: 'ui/의 화면 단위가 둘 미만이다(${units.toList()..sort()}) — '
          '상호 격리가 위반될 수조차 없다.',
    );
    expect(
      sameUnitEdges,
      isNotEmpty,
      reason: 'ui/<화면>/ -> 같은 화면 간선을 하나도 보지 못했다 — 선택자가 '
          '아무것도 고르지 않고 있다.',
    );
    expect(
      ownViewModelEdges,
      isNotEmpty,
      reason: 'widgets/ -> 자기 화면의 view_models/ 간선을 하나도 보지 못했다 '
          '— View ↔ ViewModel 1:1을 검사한다고 말하면서 실제로는 그 간선을 '
          '전혀 보지 않고 있다.',
    );
    // 가리키는 곳 없는 예외는 다음 사람에게 "여기는 공유해도 된다"고 거짓으로
    // 말한다. 규칙 10의 Firebase 허용 목록을 같은 방식으로 지킨다.
    expect(
      units,
      containsAll(_sharedUiUnits),
      reason: '_sharedUiUnits에 적힌 단위가 ui/에 실제로 없다: '
          '${_sharedUiUnits.difference(units)}',
    );
  });

  /// 배선은 한 곳이다.
  ///
  /// `XRepositoryFirebase`를 아는 파일은 `config/dependencies.dart` 하나뿐이고
  /// (구현체 자신은 당연히 예외다), 나머지 전부는 추상 타입에만 의존한다.
  /// 이름을 적는 것과 import하는 것 둘 다 막는다 — import 없이 이름만 적을
  /// 수는 없지만, 반대로 import만 해두고 `context.read<AuthRepository>()`로
  /// 받는 척하는 중간 상태를 남기지 않기 위해서다.
  ///
  /// 이것이 Clean FSD의 `nothing outside a feature imports its internals`가
  /// 지키던 캡슐화를 공식 구조로 옮긴 것이다. 그쪽의 "공개 표면"은 피처
  /// 배럴이었고, 여기서는 Repository의 추상 타입이다.
  ///
  /// 왜 중요한가: 테스트가 가짜를 끼우는 방법이 이 한 곳을 바꾸는 것이고,
  /// Firestore를 다른 것으로 바꿀 때 손댈 자리도 여기 하나다. 어딘가에서
  /// 구현체를 직접 `new` 하면 그 둘이 동시에 깨진다.
  test('Repository 구현체를 아는 파일은 config/dependencies.dart 하나다', () {
    final violations = <String>[];
    final scanned = <String>[];
    final implFiles = <String>[];
    // 유일한 합법 지점이 실제로 구현체를 알고 있다는 증거 — 이 둘이 비면
    // 선택자가 고장 난 것이다(그러면 위반 0은 아무 의미가 없다).
    final wiringImplNames = <String>[];
    final wiringImplImports = <String>[];

    bool isImpl(String libRelative) =>
        _isUnder(libRelative, p.join('data', 'repositories')) &&
        _repositoryImplSuffixes
            .any((suffix) => p.basename(libRelative).endsWith(suffix));

    for (final self in selves) {
      if (isImpl(self)) implFiles.add(self);
    }

    for (final self in selves) {
      // 구현체 파일 자신은 당연히 자기 이름을 적는다.
      if (isImpl(self)) continue;
      scanned.add(self);
      final isWiring = p.equals(self, _wiringPoint);

      final source = _withoutComments(byPath[self]!.readAsStringSync());
      for (final match in _repositoryImplPattern.allMatches(source)) {
        final line = source.substring(0, match.start).split('\n').length;
        if (isWiring) {
          wiringImplNames.add('$self:$line ${match.group(0)}');
        } else {
          violations.add('$self:$line ${match.group(0)} (이름)');
        }
      }

      for (final target in _localTargets(byPath[self]!)) {
        if (target == null) continue;
        if (!isImpl(target)) continue;
        if (isWiring) {
          wiringImplImports.add('$self -> $target');
        } else {
          violations.add('$self -> $target (import)');
        }
      }
    }

    expect(
      violations,
      isEmpty,
      reason: '구현체를 아는 자리는 $_wiringPoint 하나다 — 나머지는 추상 '
          'Repository 타입에만 의존해야 한다:\n${violations.join('\n')}',
    );
    expect(
      scanned,
      isNotEmpty,
      reason: '스캔한 파일이 0개다 — 이 규칙은 아무것도 지키지 않는다.',
    );
    expect(
      implFiles,
      isNotEmpty,
      reason: 'data/repositories/ 아래에 구현체 파일이 하나도 없다 — 숨길 '
          '구현이 없어 이 규칙은 위반될 수조차 없다. 이름 규약이 바뀌었다면 '
          '_repositoryImplKinds를 고쳐라.',
    );
    // 꼬리마다 실제로 파일이 있다는 증거. 어느 꼬리가 비면 그 종류는
    // 사라졌거나 이름이 바뀐 것이고, 그대로 두면 다음 사람이 "Local도
    // 검사되고 있다"고 잘못 읽는다. Firebase 허용 목록에 건 것과 같은
    // 종류의 가드다.
    final unusedKinds = _repositoryImplSuffixes
        .where((suffix) => !implFiles.any((f) => p.basename(f).endsWith(suffix)))
        .toList();
    expect(
      unusedKinds,
      isEmpty,
      reason: '가리키는 파일이 없는 구현체 꼬리가 있다: '
          '${unusedKinds.join(', ')}. _repositoryImplKinds에서 빼라.',
    );
    expect(
      wiringImplNames,
      isNotEmpty,
      reason: '$_wiringPoint이 구현체 이름을 하나도 적지 않는다 — 선택자가 '
          '고장 났거나 배선이 다른 곳으로 옮겨갔다. 어느 쪽이든 위반 0은 '
          '의미가 없다.',
    );
    expect(
      wiringImplImports,
      isNotEmpty,
      reason: '$_wiringPoint이 구현체 파일을 하나도 import하지 않는다 — '
          '위와 같은 이유로 위반 0이 의미가 없다.',
    );
  });

  /// DI는 합성 루트의 일이다.
  ///
  /// `package:provider`를 아는 자리는 `main.dart`·`config/dependencies.dart`·
  /// `routing/router.dart`와 `context.read`를 쓰는 화면들이다. `data/`와
  /// `domain/`은 자기가 어떻게 조립되는지 몰라야 한다 — Repository가
  /// `BuildContext`에서 의존을 꺼내기 시작하면 위젯 트리 없이는 테스트할 수
  /// 없고, DI 컨테이너를 바꾸는 일이 전송 레이어를 고치는 일이 된다.
  /// Riverpod을 걷어내는 데 레포 전체를 건드려야 했던 이유가 정확히 그
  /// 역방향 결합이었다.
  test('data/와 domain/은 package:provider를 모른다', () {
    final violations = <String>[];
    final scanned = <String>[];
    // provider를 실제로 쓰는 파일이 있다는 증거. 0개라면 선택자가 고장 났거나
    // DI 컨테이너가 바뀐 것이고, 어느 쪽이든 이 규칙은 아무 뜻이 없다.
    final providerUsers = <String>[];

    for (final self in selves) {
      final source = byPath[self]!.readAsStringSync();
      final usesProvider = _providerImportPattern.hasMatch(source);
      if (usesProvider) providerUsers.add(self);

      if (!_isUnder(self, 'data') && !_isUnder(self, 'domain')) continue;
      scanned.add(self);
      if (usesProvider) violations.add(self);
    }

    expect(
      violations,
      isEmpty,
      reason: 'data/와 domain/은 DI 컨테이너를 몰라야 한다 — 의존은 생성자로 '
          '받아라:\n${violations.join('\n')}',
    );
    expect(
      scanned,
      isNotEmpty,
      reason: 'lib/data/와 lib/domain/ 아래에서 아무 파일도 스캔되지 않았다 — '
          '입력 집합이 비어서 이 규칙은 아무것도 지키지 않는다.',
    );
    expect(
      providerUsers,
      isNotEmpty,
      reason: 'lib/ 전체에서 package:provider를 import하는 파일이 하나도 '
          '없다 — 선택자가 고장 났거나 DI 컨테이너가 바뀌었다.',
    );
  });

  /// `utils/`는 바닥이다 — 어느 레이어도 모른다.
  ///
  /// 옛 `shared/ never depends upward`를 대체한다. `lib/shared/`는 사라졌고
  /// 그 안에 살던 둘은 각자의 공식 레이어로 갈라졌다(`app_error.dart` ->
  /// `utils/`, `error_feedback.dart` -> `ui/core/ui/`). 올라가는 의존을
  /// 금지했던 그쪽 규칙은 `features/`·`pages/`·`app/`만 열거해서 다른
  /// 레이어는 못 봤는데, 여기서는 허용 목록으로 적는다: `utils/` 안쪽만.
  ///
  /// 바닥이어야 하는 이유는 `domain/`이 `utils/`를 쓴다는 데 있다 —
  /// `utils/`가 무엇이든 하나 import하면 그것이 전부 도메인의 의존이 된다.
  /// 그 전이 경로는 아래 두 규칙이 Flutter와 Firebase에 대해 실제로 막는다.
  test('utils/는 어느 레이어도 모른다', () {
    final violations = <String>[];
    final scanned = <String>[];

    for (final self in selves) {
      if (!_isUnder(self, 'utils')) continue;
      scanned.add(self);

      for (final target in _localTargets(byPath[self]!)) {
        if (target == null) continue;
        if (_isUnder(target, 'utils')) continue;
        violations.add('$self -> $target');
      }
    }

    expect(
      violations,
      isEmpty,
      reason: 'utils/는 레이어 그래프의 바닥이다 — 레이어를 import하는 도구는 '
          '도구가 아니다. 그 코드의 자리는 그 레이어 안이다:\n'
          '${violations.join('\n')}',
    );
    expect(
      scanned,
      isNotEmpty,
      reason: 'lib/utils/ 아래에서 아무 파일도 스캔되지 않았다 — 입력 집합이 '
          '비어서 이 규칙은 아무것도 지키지 않는다.',
    );
  });

  /// `lib/domain/`은 Flutter를 몰라야 한다 — **전이적으로도** 그렇다.
  ///
  /// 이 규칙이 생긴 사연: `ui/core/ui/dates.dart`가 `DateUtils.dateOnly`
  /// 한 줄 때문에 `package:flutter/material.dart`를 import했고, 그래서
  /// domain이 그 파일을 쓸 수 없었다. 결과는 주 시작 공식(`weekday % 7`)의
  /// 삼중 복제였다 — `startOfWeek`, `monthWeekRows`, 그리고 UseCase의
  /// `_startOfWeek`. 세 식이 어긋나면 달력이 **조용히** 틀린 주를 그린다.
  /// 지금은 세 곳이 `utils/dates.dart` 한 벌을 쓰고, 그 파일이 Flutter-free인
  /// 덕에 성립한다. 직접 import만 보는 규칙은 그 전제를 지키지 못한다 —
  /// 누군가 `utils/dates.dart`에 `package:flutter`를 한 줄 넣으면 domain은
  /// 간접적으로 위젯 패키지에 묶이고 아무 테스트도 빨개지지 않는다.
  /// 그래서 간선을 따라가며 닿는 파일 전부를 본다.
  test('domain/은 Flutter에 전이적으로도 의존하지 않는다', () {
    final violations = <String>[];
    // 선택자가 조용히 아무것도 고르지 않게 되는 것을 막는다 — domain/이
    // 비면 위반 0으로 공허하게 초록이 된다.
    final scanned = <String>[];

    for (final self in selves) {
      if (!_isUnder(self, 'domain')) continue;
      scanned.add(self);
      violations.addAll(_transitiveHits(self, byPath, _flutterImportPattern));
    }

    expect(
      violations.toSet().toList()..sort(),
      isEmpty,
      reason: 'domain/은 위젯 패키지를 몰라야 한다 — 간접 경로도 마찬가지다. '
          '순수 날짜 산술이 필요하면 utils/dates.dart에 둬라(그 파일은 '
          'import가 한 줄도 없다):\n${violations.join('\n')}',
    );
    expect(
      scanned,
      isNotEmpty,
      reason: 'lib/domain/ 아래에서 아무 파일도 스캔되지 않았다 — 입력 집합이 '
          '비어서 이 규칙은 아무것도 지키지 않는다.',
    );
  });

  /// 같은 이유로 Firebase SDK도 전이적으로 막는다.
  ///
  /// 아래 Firebase 허용 목록은 **디렉터리별 직접 import**만 본다. 그 목록에
  /// `utils`(firebase_core) 예외가 하나 있고, `domain/`은 `utils/`를 쓴다 —
  /// 즉 `domain/`이 `utils/app_error.dart`를 import하는 순간 도메인이
  /// firebase_core에 묶이는데 허용 목록은 그것을 전혀 보지 못한다.
  /// 지금 그 import가 없다는 것이 이 규칙이 지키는 내용이다.
  ///
  /// 도메인이 SDK에 묶이면 도메인 테스트가 Firebase 초기화를 요구하게 되고
  /// (`[core/no-app]`), 더 나쁘게는 `FirebaseException.code` 같은 전송
  /// 레이어의 어휘가 도메인 규칙에 섞여 들어온다.
  /// `signInOutcomeFromCode(String code)`가 예외 객체가 아니라 평범한
  /// 문자열을 받는 이유가 그것이다.
  test('domain/은 Firebase SDK에 전이적으로도 닿지 않는다', () {
    final violations = <String>[];
    final scanned = <String>[];

    for (final self in selves) {
      if (!_isUnder(self, 'domain')) continue;
      scanned.add(self);
      violations.addAll(_transitiveHits(self, byPath, _firebasePackagePattern));
    }

    expect(
      violations.toSet().toList()..sort(),
      isEmpty,
      reason: 'domain/은 Firebase SDK를 몰라야 한다 — 간접 경로도 '
          '마찬가지다(utils/app_error.dart가 firebase_core를 쓰는 예외를 '
          '타고 새는 것이 가장 쉬운 길이다):\n${violations.join('\n')}',
    );
    expect(
      scanned,
      isNotEmpty,
      reason: 'lib/domain/ 아래에서 아무 파일도 스캔되지 않았다 — 입력 집합이 '
          '비어서 이 규칙은 아무것도 지키지 않는다.',
    );
  });

  test('Firebase SDK imports belong to data/', () {
    final violations = <String>[];
    // 허용 목록이 **실제로 쓰이고 있다**는 증거. 디렉터리별로 센다:
    // 어느 항목이 비면 그 예외는 썩은 것이고(코드가 옮겨갔는데 예외만 남은
    // 것), 전부 비면 선택자가 고장 난 것이다. 옛 `shared/error` 예외가
    // `utils/`로 옮겨가며 한동안 가리키는 곳 없이 남아 있었다.
    final observed = <String, List<String>>{};

    for (final file in libFiles) {
      final self = p.relative(file.path, from: libDir);
      final dir = p.dirname(self);
      final allowedPackages = _firebaseAllowedPackages.entries
          .firstWhere(
            (entry) => p.equals(dir, entry.key),
            orElse: () => const MapEntry('', <String>{}),
          )
          .value;

      for (final match
          in _firebasePackagePattern.allMatches(file.readAsStringSync())) {
        final package = match.group(1)!;
        if (allowedPackages.contains(package)) {
          observed.putIfAbsent(dir, () => []).add('$self (package:$package)');
          continue;
        }
        violations.add('$self (package:$package)');
      }
    }

    expect(
      violations,
      isEmpty,
      reason: 'Firebase SDK imports belong to data/:\n${violations.join('\n')}',
    );
    final unused = _firebaseAllowedPackages.keys
        .where((dir) => !observed.containsKey(dir))
        .toList();
    expect(
      unused,
      isEmpty,
      reason: '허용 목록에 쓰이지 않는 예외가 있다: ${unused.join(', ')}. '
          '그 디렉터리에는 Firebase import가 하나도 없다 — 코드가 옮겨갔다면 '
          '예외도 같이 옮기고, 더 필요 없다면 지워라. 가리키는 곳 없는 예외는 '
          '다음 사람에게 "여기서는 SDK를 써도 된다"고 거짓으로 말한다.',
    );
  });

  /// 오류 분류는 **데이터 경계에서 한 번만** 일어난다.
  ///
  /// 공식 `Result<T>`의 오류 채널 타입은 `Exception`이다. 전환 전에는 그
  /// 자리가 `AppError`여서 "분류된 원인만 흐른다"를 타입이 강제했는데, 그
  /// 보증이 사라지자 분류가 화면으로 흩어졌다 — `toAppError(e,
  /// StackTrace.empty)`가 UI 아홉 파일 열여섯 군데에 복사됐고, 전부 스택을
  /// 버리고 있었다. 원본 스택이 살아 있는 곳은 예외를 잡은 catch 블록인데
  /// 거기서는 분류하지 않았기 때문이다.
  ///
  /// 타입으로 되돌릴 수는 없다(`Result`는 compass_app과 같은 모양으로
  /// 둔다). 대신 **부르는 자리**를 하나로 묶고 그것을 여기서 고정한다:
  ///
  ///   - `firebaseAppError`  : `data/repositories/` 안에서만. 스택이 있다.
  ///   - `toAppError`        : 문구로 바꾸는 파일 하나에서만. 마지막 그물이다.
  ///
  /// 이 규칙이 없으면 새 화면이 다시 자기 손으로 분류하기 시작하고, 그때는
  /// 컴파일도 테스트도 막아주지 않는다.
  test('오류 분류는 data/에서만 하고 UI는 문구로만 바꾼다', () {
    final classifyHome = p.join('data', 'repositories');
    final classifyDefinition = p.join(classifyHome, 'firebase_app_error.dart');
    final normalizeDefinition = p.join('utils', 'app_error.dart');
    final normalizeCaller = p.join('ui', 'core', 'ui', 'error_feedback.dart');

    final classifyPattern = RegExp(r'\bfirebaseAppError\s*\(');
    final normalizePattern = RegExp(r'\btoAppError\s*\(');

    final classifyViolations = <String>[];
    final normalizeViolations = <String>[];
    // 부르는 자리가 실제로 있다는 증거. 둘 중 하나라도 비면 선택자가
    // 고장 났거나 함수 이름이 바뀐 것이고, 위반 0은 아무 뜻이 없다.
    final classifyCallers = <String>[];
    final normalizeCallers = <String>[];

    for (final self in selves) {
      // 정의 파일은 자기 이름을 당연히 적는다.
      final isClassifyDefinition = p.equals(self, classifyDefinition);
      final isNormalizeDefinition = p.equals(self, normalizeDefinition);

      final source = _withoutComments(byPath[self]!.readAsStringSync());

      if (!isClassifyDefinition && classifyPattern.hasMatch(source)) {
        classifyCallers.add(self);
        if (!_isUnder(self, classifyHome)) classifyViolations.add(self);
      }
      if (!isNormalizeDefinition && normalizePattern.hasMatch(source)) {
        normalizeCallers.add(self);
        if (!p.equals(self, normalizeCaller)) normalizeViolations.add(self);
      }
    }

    expect(
      classifyViolations,
      isEmpty,
      reason: 'Firebase 오류 분류는 $classifyHome/ 안에서만 한다 — 거기가 '
          '예외를 잡은 자리이고 스택이 살아 있는 유일한 자리다:\n'
          '${classifyViolations.join('\n')}',
    );
    expect(
      normalizeViolations,
      isEmpty,
      reason: 'toAppError를 부르는 자리는 $normalizeCaller 하나다. 화면은 '
          '오류를 분류하지 않는다 — Repository가 이미 분류해 넘긴다:\n'
          '${normalizeViolations.join('\n')}',
    );
    expect(
      classifyCallers,
      isNotEmpty,
      reason: 'firebaseAppError를 부르는 파일이 하나도 없다 — Repository가 '
          '분류를 그만뒀거나 이름이 바뀌었다. 어느 쪽이든 UI에 날것의 '
          'FirebaseException이 흐르고 있다.',
    );

    // 위 단정은 집합이 비었는지만 본다 — 저장소 **하나**가 분류를
    // 그만둬도 나머지가 부르고 있으면 통과한다. 실제로 그 구멍을 변이
    // 테스트로 확인했으므로, Firebase 구현체마다 따로 센다.
    final silentRepositories = selves
        .where((self) =>
            _isUnder(self, classifyHome) &&
            p.basename(self).endsWith('_repository_firebase.dart') &&
            !classifyPattern
                .hasMatch(_withoutComments(byPath[self]!.readAsStringSync())))
        .toList();
    expect(
      silentRepositories,
      isEmpty,
      reason: 'Firebase 구현체인데 오류를 분류하지 않는다 — 이 저장소가 '
          '넘기는 실패는 UI에서 전부 "Something went wrong."이 된다:\n'
          '${silentRepositories.join('\n')}',
    );
    expect(
      normalizeCallers,
      isNotEmpty,
      reason: 'toAppError를 부르는 파일이 하나도 없다 — 마지막 그물이 '
          '사라졌다.',
    );
  });
}
