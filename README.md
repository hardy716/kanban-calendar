# Kanban Calendar

하나의 Flutter 코드베이스로 **6개 플랫폼**에 올린 칸반 보드. 보드와 태스크를
드래그로 옮기고, **같은 데이터를 달력으로도 본다** — 태스크에 기간을 주면
그것이 월/주/일 달력에 막대로 뜬다. 이름이 말하는 것이 그 조합이다.
로그인한 사용자별로 Firestore에 저장되고 실시간으로 동기화된다.

**[Flutter 공식 아키텍처 가이드](https://docs.flutter.dev/app-architecture/guide)를
그대로 적용하고, 그 레이어 규칙을 문서가 아니라 테스트로 강제한 것**이 이
저장소의 핵심이다.

### ▶ 바로 열어보기

| 데모 | 실제 앱 |
|---|---|
| **[hardy-kanban-demo.web.app](https://hardy-kanban-demo.web.app)** | **[hardy-kanban-board.web.app](https://hardy-kanban-board.web.app)** |
| 가입도 로그인도 없이 **링크만 열면 된다.** 보드와 태스크가 채워진 채 시작한다 | 실제 Firebase에 붙는다. 가입 후 **이메일 인증**을 거쳐야 들어간다 |
| 서버와 **한 번도 통신하지 않는다.** 무엇을 지우든 새로고침하면 처음으로 돌아온다 | 보드·태스크가 사용자별로 Firestore에 저장되고 실시간으로 동기화된다 |

둘은 **같은 코드베이스**다. 진입점에서 배선만 갈아 끼운다 —
`providersFirebase` / `providersLocal`
([왜 이렇게 했나](#데모는-어떻게-서버-없이-도는가)).

#### 2분 둘러보기

| | 해볼 것 |
|---|---|
| 1 | 보드 카드를 눌러 칸반으로 들어간다. 카드를 **다른 칼럼으로 끌어본다** — 데스크톱에서는 길게 누를 필요 없이 즉시 끌린다 |
| 2 | 카드의 **×**로 지우면 하단에 **Undo**가 뜬다 |
| 3 | 카드를 누르면 편집 창. 마감일을 넣고 상단 **Date range**로 기간을 좁혀 본다 |
| 4 | 뒤로 나와 상단 **달력 아이콘** — 월/주/일 전환, 보드 칩으로 필터, 날짜 없는 태스크는 "Unscheduled" |
| 5 | **창 폭을 좁혀 본다.** 가로 칸반이 접을 수 있는 세로 스택으로 바뀐다 |
| 6 | 상단 **⚙ → 한국어로 전환**. 화면 전체가 바뀐다 — 칸 이름("Backlog" → "백로그")과 달력 제목("November 2026" → "2026년 11월")까지 |
| 7 | 상단 **로그아웃**까지 눌러봐도 된다. 정말 로그아웃되고, 아래 자격으로 다시 들어온다 |

#### 로그인 화면이 나왔다면

처음 열면 **이미 로그인된 상태**라 로그인 화면을 볼 일이 없다. 로그아웃을
눌렀다면 아래로 들어오면 된다.

| | |
|---|---|
| 이메일 | `hardy@test.com` |
| 비밀번호 | `test123!` |

데모는 서버가 없어 **자격이 맞는지는 검사하지 않는다** — 다른 이메일·비밀번호
조합으로도 들어와진다. 다만 **형식과 정책은 똑같이 걸린다**: 이메일은
정규식을, 비밀번호는 **소문자·숫자·기호를 섞어 6자 이상**을 통과해야 한다.
위 값이 그 정책을 지키는 예다.

**데모에는 계정 메뉴(⋮)가 없다.** 거기 있는 셋 — 다른 계정으로 로그인·
비밀번호 변경·계정 탈퇴 — 이 전부 계정 저장소를 전제로 하는데 데모에는
그게 없다. 전환할 다른 계정도, 바꿀 비밀번호도, 지울 계정 레코드도 없으니
눌러도 연극일 뿐이다. 로그인과 로그아웃만 남겼다 — 그 둘은 세션을 켜고
끄는 일이라 계정 저장소가 없어도 말이 된다.

숨기는 방식에도 규칙이 있다. 위젯에 `if (데모)`를 넣지 않고
`AuthRepository.supportsAccountManagement`를 쓴다 — 화면은 "데모인가"가
아니라 **"이 배선이 계정을 들고 있는가"**를 묻고, 그 답은 조립 지점인
`routing/router.dart`에서 내려온다. 데모 동작은 구현을 갈아 끼우는 것으로
끝나야 하고, 그 규칙이 깨지면 분기가 운영 코드에 남는다.

로그인 화면에는 AppBar가 없어 언어 버튼이 **오른쪽 위에 따로** 있다(`한`/`EN`).
설정 메뉴에 넣으면 로그인하기 전에는 닿을 수 없기 때문이다.

#### 무엇을 해도 괜찮다

전부 지워도, 전부 바꿔도 **새로고침하면 처음 상태로 돌아간다.** 데이터가
브라우저 메모리에만 있기 때문이다 — 네트워크로 나가는 것이 없으니 다른
방문자에게도, 다음 방문에도 남지 않는다.

| | |
|---|---|
| 스택 | Flutter 3.41.8 / Dart 3.11.5 · provider(`ChangeNotifier`) · Firebase(Auth + Firestore) · go_router · freezed · `gen_l10n`(ko/en) |
| 플랫폼 | Android · iOS · Web · macOS · Windows · Linux |
| 규모 | `lib/` **104파일 11,255줄** (생성 코드 제외) |
| 테스트 | **800개** 통과, skip 0 — 그중 **18개가 아키텍처 규칙 자체**를 검사한다 |
| 보안 규칙 | Firestore 규칙 테스트 **34개** (에뮬레이터에 실제 요청을 쏜다) |
| 정적 분석 | `flutter analyze` 경고 0 |

규모 수치 재현:

```bash
# `gen_l10n`의 산출물도 생성 코드다 — 이름으로는 걸러지지 않아 경로로 뺀다.
excl=(! -name '*.g.dart' ! -name '*.freezed.dart' ! -name '*.gen.dart'
      ! -path 'lib/ui/core/localization/generated/*')
find lib -name '*.dart' "${excl[@]}" | wc -l
find lib -name '*.dart' "${excl[@]}" -exec cat {} + | wc -l
```

---

## 화면

**하나의 코드베이스가 폭에 따라 다르게 접힌다.** 아래는 6개 플랫폼 중 셋이다.

### 데스크톱 — 칸반 보드

![데스크톱 칸반 보드](docs/images/desktop-kanban.png)

컬럼이 나란히 선다. 각 태스크에 보드 색과 기간이 붙는다.

### 데스크톱 — 캘린더 월간 뷰

![웹 캘린더 월간 뷰](docs/images/web-calendar.png)

같은 태스크가 날짜 축으로 다시 그려진다. 막대 색은 보드 색이고, 상단 칩으로
보드를 걸러낸다.

### 모바일

| 칸반 | 캘린더 · 일간 | 라이트 모드 |
|:-:|:-:|:-:|
| <img src="docs/images/mobile-kanban.png" width="260" alt="모바일 칸반"> | <img src="docs/images/mobile-calendar.png" width="260" alt="모바일 캘린더 일간"> | <img src="docs/images/mobile-light.png" width="260" alt="모바일 라이트 모드"> |

폭이 좁아지면 컬럼이 세로로 쌓이고, 일간 뷰는 막대 대신 카드 목록이 된다.

지원 하한인 **360px**은 추측이 아니라 측정값이다 — 2020~2060년 492개 월/연
라벨을 실제 폰트로 재서 AppBar 슬롯에 들어가는지 테스트가
단정한다([근거](docs/decisions/2026-10-22-calendar-view.md)).

---

## 기능

### 칸반 보드

- 태스크를 **6단계 상태**(`backlog` → `ready` → `inProgress` → `inReview` →
  `done` / `fix`)로 드래그해 옮긴다
- **포인터 종류에 맞는 드래그** — 마우스는 누르는 즉시 끌리고, 터치는 길게
  눌러야 시작된다. 데스크톱에서 길게 눌러야 하는 것도, 모바일에서 스크롤하려다
  카드가 끌려오는 것도 둘 다 결함이라, 한 위젯 안에 제스처 인식기를 둘 둔다
- 끌고 가장자리에 머무르면 **자동 스크롤**
- 삭제하면 **Undo** 스낵바 — 같은 id로 되살린다
- 보드별 색, 태스크 설명·시작일·마감일

### 캘린더

- **월 / 주 / 일** 3모드. 태스크를 기간 막대로 배치한다
- 여러 보드를 가로질러 보고, **보드별 색 필터**로 좁힌다
- 날짜가 없는 태스크는 **미배치 시트**로 따로 모은다
- 막대가 겹치지 않게 줄을 쌓는 계산은 `CalendarRowsUseCase`가 맡는다

### 그 밖에

- **날짜 범위 필터** — 지금 보이는 태스크 수를 함께 표시한다
- **다크 모드** — 기기별로 영속한다(계정이 아니라 기기에 묶이는 설정이다)
- **한국어 / 영어** — 앱 안에서 전환하고 기기에 영속한다. 고른 적이 없으면
  기기 언어를 따른다. 화면에 나가는 문구는 **전부** ARB 두 벌에 있고
  (`lib/ui/core/localization/arb/`, 각 136키), 코드에 하드코딩된 문구는 0이다.
  날짜·요일·월 이름과 복수형은 `intl`의 `DateFormat`과 ARB plural이 맡는다 —
  어순까지 다르기 때문이다(`Friday, October 23, 2026` vs `2026년 10월 23일
  금요일`). 테스트가 **두 언어 모두에서** 같은 기대를 돌린다: 한쪽만 재면
  번역 누락이 초록으로 남고 그 언어 사용자만 깨진 화면을 본다
- **테마와 언어는 AppBar의 설정 메뉴 하나에 함께 있다.** 아이콘을 둘로
  나누면 달력 AppBar의 제목 슬롯이 168 → 128px로 줄어 월 라벨이 잘린다
  (`month_label_width_test.dart`가 2020~2060년 × 12개월 × 2언어 = 984개
  라벨을 실제 폰트로 재서 막는다). 로그인 화면만 예외로 언어 버튼을 따로
  두는데, 거기엔 AppBar가 없고 — 읽을 수 없는 언어로 뜬 첫 화면에 전환이
  없으면 그 기능은 필요한 순간에 없는 것이다
- **이메일 인증 가입 · 비밀번호 재설정 · 비밀번호 변경 · 계정 탈퇴**
- **다른 계정으로 로그인** — ⋮ 메뉴에서 자격을 입력하면 그 계정으로 갈아탄다.
  **데모에는 계정 메뉴가 통째로 없다** — 전환·비밀번호 변경·탈퇴 셋 다
  계정 저장소를 전제로 하는데 거기엔 없다. 숨기는 방식도 `if (데모)`가
  아니라 `AuthRepository.supportsAccountManagement`다.
  **먼저 로그아웃하지 않는다**: 로그인이 성공한 뒤에만 세션을 끊으므로
  비밀번호 오타로 쓰던 세션을 잃지 않는다. 같은 계정은 서버에 묻기 전에
  걸러 안내한다(대소문자 무시)
- **자격 정책** — 이메일은 정규식, 비밀번호는 **소문자·숫자·기호 혼합 6자
  이상**. 가입·로그인·비밀번호 변경 **모두**에 건다. 기호는 **서버가
  인정하는 목록**과 같은 집합을 쓴다 — `+`·`=`는 Identity Platform의
  `allowedNonAlphanumericCharacters`에 없어서, "아무 기호나"로 두면
  `abc123+`가 폼을 통과한 뒤 서버에서 거절당하고 사용자는 이유를 알 수 없다
- **같은 규칙을 서버에도 건다.** 폼만으로는 비밀번호 **재설정**을 막을 수
  없다 — 그 흐름은 Firebase가 호스팅하는 페이지라 이 앱의 폼을 거치지
  않는다. Identity Platform의 password policy를 같은 조건으로 켜 두어,
  재설정·변경·가입 어느 경로로도 약한 비밀번호가 들어오지 못하게 한다
- **비밀번호 재설정은 이메일만 검증한다.** 폼 전체를 검증하면 비밀번호 칸이
  함께 빨개지는데, 그 버튼은 비밀번호를 **모르는** 사람이 누른다. 검증 없이
  서버로 보내던 때는 빈 칸으로 눌러도 Firebase까지 갔고 `invalid-email`이
  오류 매핑에 없어 "문제가 발생했습니다"라는 일반 문구가 돌아왔다 —
  비밀번호를 잊은 사람에게 가장 쓸모없는 답이다
- **정책에 막힌 사람에게는 탈출구가 있다.** 정책 이전에 만들어진 비밀번호는
  서버에서 여전히 유효한데 폼이 막으므로, 로그인 화면에 **Reset Password를
  항상 띄운다**. 오류 배너 안에 두면 안 되는 이유: 폼 validator에 막히면
  제출이 서버까지 가지 않아 배너 자체가 뜨지 않는다
- **비밀번호 변경은 현재 비밀번호에 정책을 걸지 않는다.** 그것은 이미 존재하는
  값이고 정책은 그 뒤에 생겼을 수 있다. 걸면 **정책을 도입한 바로 그
  사람들이** 바꾸지도 못하고 갇힌다
- **반응형** — 데스크톱의 가로 칸반이 좁은 폭에서는 접을 수 있는 세로 스택이 된다

---

## 아키텍처

정본은 Flutter 팀의
[App architecture guide](https://docs.flutter.dev/app-architecture/guide)이고,
그것을 실제 앱으로 구현한 참조물이
[compass_app](https://github.com/flutter/samples/tree/main/compass_app)이다.
둘을 **재해석하지 않고 그대로 따라갔다.**

### 레이어는 둘, 선택적으로 셋

```
┌─ UI ─────────────────────────────────────────┐
│  View  ──watch──▶  ViewModel                 │   화면이 보여줄 상태와
│  (위젯)            (ChangeNotifier)           │   사용자 사건의 처리
└──────────────────────┬───────────────────────┘
                       │
         ┌─ Domain (선택) ───────────────┐
         │  Model      순수 Dart 데이터  │   여러 Repository를 걸치거나
         │  UseCase    걸치는 규칙       │   지나치게 복잡한 계산만
         └─────────────┬─────────────────┘
                       │
┌─ Data ───────────────▼───────────────────────┐
│  Repository   모델 데이터의 단일 진실        │
│  Service      상태 없는 SDK/API 래퍼         │
└──────────────────────────────────────────────┘
```

가이드가 명문으로 못 박는 것 네 가지가 이 구조의 전부다.

1. **View ↔ ViewModel은 1:1이다.** 화면 하나에 ViewModel 하나. ViewModel이
   화면 둘에 걸치면 생명주기의 소유자가 둘이 된다.
2. **Repository는 모델 데이터의 단일 진실이고, 서로를 모른다**
   ("Repositories should never be aware of each other"). 둘을 걸쳐야 하는
   동작의 자리는 UseCase다.
3. **Service는 상태가 없다.** SDK 하나를 감싸는 가장 얇은 층이고 도메인 모델을
   모른다. Firestore 스냅샷을 도메인 모델로 바꾸는 것은 Repository의 일이다.
4. **Domain 레이어는 선택이다.** 가이드 자신이 "optional"이라고 적는다.
   UseCase는 제 몫을 증명할 때만 만든다 — ViewModel 하나에서만 쓰이고 복잡하지도
   않은 로직을 UseCase로 빼는 것은 파일만 늘리는 일이다.

### 실패를 값으로 다룬다

`Result<T>`(`Ok` / `Error`)와 `Command0`/`Command1`이 뼈대다.

**핵심은 도메인 결과와 인프라 실패를 섞지 않는 것이다.** "비밀번호가 틀렸다"는
서버와 통신이 됐고 답을 받았다는 뜻이라 **실패가 아니다**. 네트워크 장애와 같은
통에 넣으면 화면은 "다시 시도해 주세요"밖에 말할 수 없다. 그래서 자격 오류는
`Result.ok(InvalidCredentials())`로 오고, 네트워크 장애만 `Result.error`로 온다.

`Command`는 실행 중·실패 상태를 들고 **재진입을 막는다**. 버튼이 try/catch 없이
`command.execute()`를 부르고, 로딩 스피너는 `command.running`을 본다.

### 적용

```
lib/
├─ main.dart                  Firebase 배선으로 띄운다                   1파일
├─ main_demo.dart             메모리 배선으로 띄운다 (데모)              1파일
├─ config/                                                              2파일
│   ├─ dependencies.dart      단일 DI 지점. 구현체를 아는 유일한 파일
│   └─ assets.dart            번들 자산의 경로 상수
├─ data/                                                               21파일
│   ├─ services/              상태 없는 SDK 래퍼 + model/ 매퍼
│   │   └─ local/             번들 JSON을 도메인 모델로 읽는 Service
│   ├─ repositories/{auth,board,task,settings}/   추상 + 구현
│   └─ repositories/shared/   구현들이 함께 쓰는 조각(오류 분류·재시도)
├─ domain/                                                             14파일
│   ├─ models/{auth,board,calendar,filter,task}/   순수 Dart
│   └─ use_cases/{board,calendar,task}/            셋뿐이다
├─ routing/                   router.dart · routes.dart                 2파일
├─ ui/                                                                 58파일
│   ├─ core/localization/      ARB 두 벌 + 생성물 (번역 **데이터**)
│   ├─ core/{themes,ui}/       테마 데이터 + 어느 화면이든 쓰는 **범용** 위젯
│   ├─ account/{view_models,widgets}/   로그아웃·계정전환·비번변경·탈퇴
│   ├─ settings/{view_models,widgets}/  테마·언어 (상태와 전환 UI)
│   ├─ task/widgets/           칸반·달력이 함께 여는 태스크 편집 창
│   └─ {board_list,calendar,kanban,login}/{view_models,widgets}/
└─ utils/                     result · command · dates · app_error      5파일

assets/demo/{boards,tasks}.json   데모 빌드의 초기 내용
l10n.yaml                         ARB → Dart 생성 설정
```

- **화면은 넷**(`board_list` · `calendar` · `kanban` · `login`)이고 각자 ViewModel
  하나를 갖는다. 라우트가 아닌 공유 단위가 셋 더 있다
  (`account` · `settings` · `task`) — compass_app의 `ui/auth/logout/`과 같은
  모양이다. 화면끼리는 서로를 모르고, 이 셋과 `core`만 가져다 쓴다
  (아키텍처 규칙 6). **`core`에는 데이터와 범용 위젯만 남긴다** — 저장소를
  물고 상태를 들고 있는 ViewModel은 `settings`로 나왔다. 한때 테마·언어
  기능이 네 디렉터리에 흩어져 있었다.
- **compass는 `ui/auth/` 아래에 `login/`과 `logout/`을 중첩하는데, 여기서는
  `login`과 `account`를 나란히 둔다.** 담는 것이 다르기도 하고(탈퇴는
  `BoardRepository`·`TaskRepository`까지 쓴다 — 인증이 아니라 계정 관리다),
  중첩하면 격리 규칙의 눈이 나빠지기 때문이다: 단위를 `ui/` 바로 아래 첫
  디렉터리로 보므로 `ui/auth/login/`과 `ui/auth/logout/`은 **한 단위**가 되고,
  그러면 로그인 화면과 계정 위젯이 서로를 끌어와도 아무 말이 나오지 않는다. 앱 전체가 공유하는 `ThemeViewModel`·`LocaleViewModel`만
  화면이 아니라 `config/dependencies.dart`에서 만든다 — 둘 다 `lazy: false`다.
  첫 프레임부터 올바른 테마·언어로 그려야 깜빡임이 없다.
- **Repository는 넷**(`auth` · `board` · `task` · `settings`). 각각 추상 클래스와
  구현으로 되어 있고, 소비자가 보는 타입은 추상 쪽뿐이다. 테마·언어 설정만
  Firebase가 아니라 로컬 저장소를 쓴다 — 계정이 아니라 기기에 묶이는 값이다.
  그 둘을 읽고 쓰는 ViewModel 둘이 `ui/settings/view_models/`에 있다.
- **UseCase는 셋뿐이다.** "선택"이라 한 레이어를 격식으로 채우지 않았다. 셋
  각각이 제 몫을 적어 두고 있다 — `DeleteBoardWithTasksUseCase`(Repository 둘을
  걸친다), `CalendarRowsUseCase`(계산이 지나치게 복잡하다),
  `VisibleTasksUseCase`(화면 둘이 같은 필터링을 쓴다).
- **배선은 `config/dependencies.dart` 한 파일이다.** 위젯 트리 어디에서도
  `new`로 Repository를 만들지 않는다. 두 배선(`providersFirebase` ·
  `providersLocal`)이 공유하는 것은 `_sharedProviders`로 한 번만 적는다 —
  compass_app과 같은 모양이고, 복사해 두면 하나를 고치고 다른 쪽을 잊는다.
- **데모의 초기 데이터는 `assets/demo/*.json`에 있고 `LocalDataService`가
  읽는다.** 날짜는 절대값이 아니라 오프셋(`createdDaysAgo` 등)으로 적는다 —
  고정 날짜를 박으면 몇 달 뒤 달력이 과거만 가득한 채로 열린다.

### 데모는 어떻게 서버 없이 도는가

위의 라이브 데모는 **이 구조가 장식이 아니라는 증거**다.

```
lib/main.dart        → providersFirebase()   → Firebase Auth + Firestore
lib/main_demo.dart   → providersLocal()      → 메모리, 네트워크 0
```

두 진입점의 차이는 **배선 한 줄**이다. 화면도 ViewModel도 라우터도 UseCase도
그대로 쓴다 — 소비자가 보는 타입이 `BoardRepository`이지
`BoardRepositoryFirebase`가 아니기 때문이다. `*RepositoryMemory` 셋을 더하고
`config/dependencies.dart`에 목록 하나를 추가한 것이 전부다.

데모에는 **계정 관리 셋**(비밀번호 변경·계정 전환·탈퇴)**이 없다.** 메모리
저장소에는 바꿀 비밀번호도, 옮겨 갈 계정도, 지울 계정도 없기 때문이다 —
눌러도 아무 일이 없는 버튼을 두면 "고장 났다"로 읽힌다.

**다만 화면이 "데모인가"를 묻지는 않는다.** `AuthRepository`가
`supportsAccountManagement`를 내고, 메모리 구현이 `false`를 돌려주고,
`config/dependencies.dart`가 그것을 위젯에 내려보낸다. 분기는 **배선**에
있고 위젯에는 없다 — `if (demo)`가 운영 코드에 섞이기 시작하면 방문자가
보는 앱과 실제 앱이 조용히 갈라진다.

로그인·로그아웃은 그대로 동작한다. 로그아웃하면 정말 로그아웃되고, 다시
들어오면 같은 작업 공간이 있다.

영속하지 않는 것도 의도다. 서버에 데모 계정을 두는 길도 있었지만 그러면
공개된 비밀번호와 "누구나 지울 수 있는 계정"이 따라온다 — **Auth 계정 삭제는
Firestore 규칙으로 막을 수 없다.** 메모리로 내리면 그 문제 자체가 사라진다.

덤으로 데모의 CSP는 운영보다 좁다. Firebase를 전혀 쓰지 않아 인라인 스크립트가
없으므로 `script-src`에서 **`'unsafe-inline'`을 뺐다** — 운영에서 그걸 못 뺀
이유가 Flutter가 아니라 FlutterFire라는 것을 데모가 증명한다.

---

## 규칙을 테스트가 강제한다

**이 저장소에서 가장 중요한 파일은 `test/architecture/dependency_rule_test.dart`다.**
아키텍처 규칙은 보통 README에 적히고 리뷰에서 잊힌다. 그래서 `lib/` 전체의
`import`/`export`를 파싱해 규칙을 검사하는 테스트를 직접 뒀다.

### 방향·경계 규칙 열한 개

| # | 규칙 | 막는 것 |
|---|---|---|
| 1 | `ui/`는 `data/services/`를 import하지 않는다 | ViewModel이 SDK의 모양을 직접 보는 것 |
| 2 | `domain/`은 바깥 레이어를 import하지 않는다 | 도메인이 UI·라우팅·DI를 아는 것 |
| 3 | Repository들은 서로를 모른다 | 두 Repository가 한 덩어리가 되는 것 |
| 4 | `ui/`의 화면 단위는 서로를 모른다 (`core`·`account`·`settings`·`task`만 공유) | View ↔ ViewModel 1:1이 깨지는 것 |
| 5 | 구현체를 아는 파일은 `config/dependencies.dart` 하나다 | 구현체를 직접 `new` 하는 자리가 생기는 것 |
| 6 | `data/`와 `domain/`은 `package:provider`를 모른다 | 전송·도메인이 DI 컨테이너에 묶이는 것 |
| 7 | `utils/`는 어느 레이어도 모른다 | 바닥이 천장을 참조하는 것 |
| 8 | `domain/`은 Flutter에 **전이적으로도** 의존하지 않는다 | 한 파일만 끼워 우회하는 것 |
| 9 | `domain/`은 Firebase SDK에 **전이적으로도** 닿지 않는다 | 예외를 타고 새는 것 |
| 10 | Firebase SDK import는 `data/`에만 | 도메인·UI에 SDK가 침투하는 것 |
| 11 | 오류 분류는 `data/`에서만 하고 UI는 문구로만 바꾼다 | 화면마다 SDK 코드를 제각기 해석하는 것 |

규칙 8·9가 **전이적**인 데는 사연이 있다. `dates.dart`가 `DateUtils.dateOnly`
한 줄 때문에 `package:flutter/material.dart`를 import하고 있었고, 그래서
`domain/`이 그 파일을 쓸 수 없었다. 결과는 주 시작 공식 `day - (weekday % 7)`의
**삼중 복제**였다 — 세 식이 어긋나면 예외도 빨간 테스트도 없이 달력이 조용히
틀린 주를 그린다. 직접 import만 보는 규칙은 누군가 중간에 한 줄을 넣는 경로를
못 보므로, import 간선을 따라가며 **닿는 파일 전부**를 본다.

### 메타 규칙 일곱 개 — 공허한 초록을 막는다

위 규칙은 전부 "위반 0개면 통과"다. 그래서 **선택자가 아무것도 못 고르면 통과해
버린다.** 분류기가 조용히 고장 나거나 코드가 다른 디렉터리로 옮겨가면, 테스트는
영원히 초록인데 규칙은 하나도 지켜지지 않는 상태가 된다.

- **`lib/`가 비어 있지 않다.**
- **`lib/` 최상위 레이어가 알려진 집합을 벗어나지 않는다.** 레이어가 늘어나는
  것 자체를 실패로 만들어, 레이어를 추가할 때 그것을 검사하는 규칙도 같이
  추가하게 한다.
- **`test/` 최상위가 `lib/` 최상위를 벗어나지 않는다.** 테스트 트리가 코드
  트리에서 조용히 떠내려가는 것을 막는다.
- **`lib/`의 모든 파일이 진입점에서 닿는다.** 분석기는 죽은 파일을 잡지
  못한다 — 공개 선언은 "밖에서 쓸 수도 있다"고 보기 때문이다. 이 규칙이
  없는 동안 둘이 남아 있었고, 그중 `themes/texts.dart`는 단순한 낭비가
  아니라 **경쟁하는 체계**였다: 140줄짜리 타이포그래피 토큰인데 앱은
  `theme.textTheme`을 쓴다. 다음 사람이 `AppTexts.b5`를 쓰기 시작하면
  타이포그래피가 두 벌로 갈라진다.
- **분류기 자체 테스트 셋.** 느슨한 `.dart` 파일을 화면 단위나 Repository로
  오분류하지 않는지, `data/repositories/shared/`를 Repository로 세지 않는지
  하드코딩된 경로 표로 검사한다. 오분류하면 그 파일의 import
  줄이 **존재하지 않는 간선**으로 둔갑해 격리 검사를 오염시킨다.

그리고 **열한 개 규칙 전부가 각자 비공허성 가드를 들고 있다.** 예컨대 규칙 3은
"Repository 디렉터리가 둘 이상"을 먼저 단정한다 — 하나면 "서로"가 없다. 규칙
10은 **허용 목록의 모든 항목이 실제로 쓰이고 있는지**까지 본다. 가리키는 곳 없는
예외는 다음 사람에게 "여기서는 SDK를 써도 된다"고 거짓으로 말하기 때문이다.
이 마지막 가드는 실제로 썩은 예외를 하나 잡았다.

### 테스트가 실제로 잡은 것

- **DST 구간에서 달력 줄이 하루를 잃는 단정.**
  `end.difference(start).inDays`는 **경과 시간**을 세므로 일광절약시각 전환이
  끼면 23시간이 나와 내림으로 하루를 잃는다. 호스트 타임존이 `Asia/Seoul`(DST
  없음)이라 기본 실행으로는 **구조적으로 영원히 안 보이던** 실패다. 그래서
  `TZ=America/New_York`로도 전체 스위트를 돌린다.
- **DI 목록의 구멍.** 어느 시점에 UseCase 하나가 provider 목록에서 빠졌는데도
  `analyze`·`test`가 전부 초록이었다 — 라우트의 `context.read()`는 타입 추론으로
  조용히 컴파일되고, 화면 테스트는 ViewModel을 손으로 만들어 넣으니 DI 목록을
  보지 않기 때문이다. 지금은 가짜 SDK를 끼운 뒤 **그래프 전체가 실제로 풀리는지**
  단정하는 테스트가 있다.
- **소유권 재할당 취약점.** 아래 "보안" 참고.

---

## 보안

**`firestore.rules`가 이 앱의 유일한 방어선이다.** 클라이언트의 `ownerId` 필터는
쿼리를 좁힐 뿐이고, 누구든 REST로 직접 요청을 만들 수 있다.

- **소유권은 만들 때 정해지고 그 뒤로 바뀌지 않는다.** `allow write`는 update를
  포함하는데 `resource.data`는 **쓰기 전** 문서라, 이 단정이 없으면 자기 문서를
  수정하면서 `ownerId`를 **남의 uid로 바꿔 밀어 넣을 수 있었다.** 읽기가 막혀
  있어 유출은 아니지만, 상대 uid만 알면 임의의 문서를 남의 보드에 넣을 수 있다.
- **이메일 인증을 서버에서 다시 강제한다.** 앱도 검사하지만 그건 클라이언트의
  판단이다. Auth REST로 미인증 계정의 토큰을 직접 받으면 앱을 거치지 않고
  백엔드를 쓸 수 있으므로 같은 조건을 규칙에 한 번 더 건다.
- **계정 탈퇴는 데이터를 계정보다 먼저 지운다.** 순서를 뒤집으면 토큰이 무효가
  되고, 규칙이 모든 문서에 `ownerId == request.auth.uid`를 요구하므로 **남은
  문서를 지울 수 있는 주체가 세상에서 사라진다.** 읽을 수도 지울 수도 없는 문서가
  과금 대상으로 영원히 남는다. 그 순서를 테스트가 호출 순서로 못 박는다.

규칙은 **에뮬레이터에 실제 요청을 쏘는 테스트 34개**로 검증한다. 단일 문서
읽기/쓰기뿐 아니라, Firestore가 쿼리를 문서가 아니라 **필터**로 검증한다는
성질까지 본다 — `ownerId` 동등 필터가 빠진 컬렉션 쿼리는 빈 결과가 아니라
permission-denied로 거부된다.

```bash
./firestore_rules_test/run.sh
```

---

## 실행

```bash
# Flutter는 PATH에 없다 — fvm 경로를 쓴다
~/fvm/versions/3.41.8/bin/flutter pub get
~/fvm/versions/3.41.8/bin/flutter run

# 검사
~/fvm/versions/3.41.8/bin/flutter analyze
~/fvm/versions/3.41.8/bin/flutter test
TZ=America/New_York ~/fvm/versions/3.41.8/bin/flutter test
~/fvm/versions/3.41.8/bin/dart run build_runner build && git diff --exit-code
```

**세 번째**(`TZ=America/New_York`)는 중복이 아니다. 호스트 타임존이
`Asia/Seoul`이고 **한국에는 일광절약시각 전환이 없다.** 그래서 날짜 산술이 DST
전환 구간을 넘을 때만 드러나는 버그는 기본 타임존 실행으로는 **구조적으로 영원히
안 보인다.**

**네 번째**는 `@freezed`/`@JsonSerializable` 선언이나 `assets/`를 고친 뒤 커밋
전에 돌린다 — 커밋된 생성 파일 6개가 낡았는지 잡는 유일한 수단이다.

Firebase 설정을 다시 생성해야 하면 출력 경로를 붙인다 — `firebase_options.dart`는
`lib/`가 아니라 `lib/data/services/` 아래 있다.

```bash
flutterfire configure --out=lib/data/services/firebase_options.dart
```

---

## 배포

Firebase 프로젝트는 `.firebaserc`에 박혀 있어 아래 명령들은 `--project` 없이 돈다.

### Firestore — 규칙과 인덱스

```bash
./firestore_rules_test/run.sh        # 규칙 테스트 34개부터
firebase deploy --only firestore
```

#### 비밀번호 정책 — 저장소 밖에 있는 설정

클라이언트 정책(`domain/models/auth/credential_policy.dart`)과 **같은 규칙**이
Firebase Identity Platform에도 걸려 있다. 둘 중 하나만 있으면 구멍이 난다:

- 서버만 있으면 → 사용자가 서버에 갔다가 일반 오류를 받는다(어디가 틀렸는지
  모른다)
- 클라이언트만 있으면 → **비밀번호 재설정으로 우회된다.** 그 페이지는
  Firebase가 호스팅하고 이 앱의 폼을 거치지 않는다

```bash
# 현재 정책 읽기 (firebase CLI 로그인 상태의 토큰을 쓴다)
TOK=$(python3 -c "import json,os;print(json.load(open(os.path.expanduser(
  '~/.config/configstore/firebase-tools.json')))['tokens']['access_token'])")
curl -s -H "Authorization: Bearer $TOK" \
  "https://identitytoolkit.googleapis.com/admin/v2/projects/hardy-kanban-board/config" \
  | python3 -m json.tool | grep -A12 passwordPolicyConfig
```

클라이언트가 "영문"이 아니라 **"소문자"**를 요구하는 이유가 여기 있다 —
Identity Platform이 표현할 수 있는 조건이 `containsLowercaseCharacter`뿐이라,
"영문 아무거나"로 두면 `ABCDEF1!`이 폼은 통과하고 서버에서 거절당한다.

`firestore.indexes.json`은 **지우지 마라.** 보드 목록(`ownerId` + `createdAt`)과
칸반(`ownerId` + `boardId` + `createdAt`)이 복합 인덱스를 요구한다. 이 파일이
없으면 콘솔에서 손으로 만든 인덱스가 저장소 어디에도 남지 않고, 프로젝트를 다시
만드는 순간 두 화면이 `failed-precondition`으로 죽는다.

### 웹 — Firebase Hosting (두 사이트)

```bash
# 실제 앱
~/fvm/versions/3.41.8/bin/flutter build web --release -o build/web
firebase deploy --only hosting:app

# 데모 — 진입점과 출력 디렉터리가 **둘 다** 다르다
~/fvm/versions/3.41.8/bin/flutter build web --release \
  -t lib/main_demo.dart -o build/web_demo
firebase deploy --only hosting:demo
```

출력 디렉터리를 나눈 이유: 둘 다 `build/web`에 쓰면 데모를 빌드한 직후
`hosting:app`을 배포했을 때 **데모가 운영에 올라간다.** 디렉터리가 다르면
그 사고가 구조적으로 불가능하다.

보안 헤더와 캐시 정책은 `firebase.json`의 `hosting.headers`에 있다. 기본은
`no-cache`이고 해시가 박힌 경로만 길게 캐시한다 — `index.html`에만 `no-cache`를
걸면 `/`나 딥링크에는 그 규칙이 붙지 않아(헤더는 원래 요청 경로로 매칭된다) 옛
번들이 한 시간 동안 남는다. CSP의 `script-src`에 `'unsafe-inline'`이 남아 있는
이유는 [결정 기록](docs/decisions/2026-11-16-web-csp.md)에 적어 뒀다.

### 번들 ID

네 플랫폼 모두 `com.hardy.kanbanboard`다. Firebase는 앱을 번들 ID로 식별하므로
**iOS와 macOS는 같은 앱 등록을 공유한다**(같은 ID로 두 개를 만들 수 없다).

바꾸려면 Firebase 콘솔에서 앱을 새로 만들고 설정 파일 셋을 모두 갈아야 한다 —
`android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`,
`lib/data/services/firebase_options.dart`. 하나만 고치면 그 플랫폼만 조용히
인증에 실패한다.

**스토어에 올린 뒤에는 영구적으로 바꿀 수 없다.** 처음 제출 전에 확정해라.

### Android — 릴리스 서명

`android/key.properties`와 키스토어는 **저장소에 없다**(`.gitignore` 참고).

```bash
cp android/key.properties.example android/key.properties
chmod 600 android/key.properties
~/fvm/versions/3.41.8/bin/flutter build appbundle --release
```

`key.properties`가 없으면 릴리스 빌드는 **디버그 키로 넘어가지 않고 실패한다.**
디버그 키로 서명된 앱은 누구나 같은 키로 업데이트를 밀어 넣을 수 있어서, 조용히
통과하는 쪽이 훨씬 위험하다.

### iOS — 아직 제출하지 않았다

빌드는 된다.

```bash
~/fvm/versions/3.41.8/bin/flutter build ios --release
```

App Store에 올리려면 **Apple Developer Program 멤버십**(연 $99)과 배포
프로비저닝 프로파일이 필요하다. `DEVELOPMENT_TEAM`은 설정돼 있지만
`PROVISIONING_PROFILE_SPECIFIER`는 비어 있다 — 로컬 실행과 시뮬레이터는
그대로 되고, 제출만 막힌다. 프로파일을 받은 뒤 Xcode에서
Product → Archive → Distribute로 간다.

아이콘은 준비돼 있다. `Icon-App-1024x1024@1x.png`를 포함한 15개가
`Contents.json`이 요구하는 크기와 정확히 맞고 **알파 채널이 없다** —
투명도가 있는 아이콘은 App Store가 거부한다.

### 배포 전 확인

빌드 산출물이 한 번 불완전했던 적이 있다(`manifest.json`·`favicon.png`·
`flutter_service_worker.js` 누락). 재현되지 않아 원인을 못 찾았으므로 올리기
전에 세어 본다.

```bash
ls build/web | wc -l        # 11
ls build/web_demo | wc -l   # 11
```

그리고 `/assets/**`는 **7일 캐시**다. 깨진 번들을 한 번 올리면 그것을 받은
브라우저에 일주일 남는다 — 고친 뒤에도 화면이 그대로면 앱이 아니라 캐시를
의심할 것.

---

## 설계 출처

- [Flutter App architecture guide](https://docs.flutter.dev/app-architecture/guide)
  — 레이어 정의, Repository·Service의 책임
- [Architecture case study](https://docs.flutter.dev/app-architecture/case-study)
  — compass_app을 따라가며 쓴 해설
- [compass_app](https://github.com/flutter/samples/tree/main/compass_app)
  — 참조 구현. `utils/result.dart`·`utils/command.dart`,
  `config/dependencies.dart`, `routing/routes.dart`의 모양이 전부 여기서 왔다

`lib/utils/result.dart`와 `lib/utils/command.dart`는 compass_app의 같은 파일을
출처 주석과 함께 그대로 가져온 것이다.

---

## 더 읽을거리

- [공식 아키텍처 적용 결정 기록](docs/decisions/2026-11-12-official-architecture-migration.md)
  — 갈림길 셋, 적용 순서, 비용과 수익, 테스트 수 궤적
- [캘린더 뷰 결정 기록](docs/decisions/2026-10-22-calendar-view.md) — 반응형 임계치,
  색 대비 48조합 측정, AppBar 슬롯 공식 `W − 192` 등 측정값과 재현 명령
- [웹 CSP 결정 기록](docs/decisions/2026-11-16-web-csp.md) — `'unsafe-inline'`을
  남긴 이유와 시도한 대안들
