# kanban-board

Flutter로 만든 칸반 보드. **Flutter 공식 아키텍처 가이드**를 그대로 적용하고, 그
레이어 규칙을 **문서가 아니라 테스트로 강제**한 것이 이 브랜치의 핵심이다.

> **이 브랜치는 비교군이다.** `arch/flutter-official`은 같은 앱을 서로 다른
> 아키텍처로 다시 지어 보는 `arch/*` 묶음(`arch/mvc` · `arch/mvp` · `arch/mvvm` ·
> `arch/viper`)의 하나다. 이 저장소가 원래 쓰던 자작 **Clean FSD** 버전은
> `feat/kanban-mobile-drag-autoscroll`에 그대로 남아 있다.

| | |
|---|---|
| 스택 | Flutter 3.41.8 / Dart 3.11.5 · provider 6.1.5(`ChangeNotifier`) · Firebase(Auth + Firestore) · go_router 16.0.0 · freezed |
| 규모 | `lib/` 79파일 8,035줄 (생성 코드 제외) |
| 테스트 | 55파일 **492개** 통과, skip 0 — 그중 **아키텍처 규칙 테스트 1파일**이 레이어 의존성을 검사한다 |
| 플랫폼 | Android · iOS · Web · macOS · Windows · Linux |
| 정적 분석 | `flutter analyze` 경고 0 |

규모 수치 재현:

```bash
find lib -name '*.dart' ! -name '*.g.dart' ! -name '*.freezed.dart' ! -name '*.gen.dart' | wc -l
find lib -name '*.dart' ! -name '*.g.dart' ! -name '*.freezed.dart' ! -name '*.gen.dart' -exec cat {} + | wc -l
```

---

## 화면

**하나의 코드베이스로 6개 플랫폼에 올린다.** 아래는 그중 셋이다.

### 데스크톱 — macOS

![데스크톱 칸반 보드](docs/images/desktop-kanban.png)

### 웹 — 브라우저

![웹 캘린더 월간 뷰](docs/images/web-calendar.png)

### 모바일 — Android · iOS

| 칸반 | 캘린더 · 일간 | 다크 모드 |
|:-:|:-:|:-:|
| <img src="docs/images/mobile-kanban.png" width="260" alt="모바일 칸반"> | <img src="docs/images/mobile-calendar.png" width="260" alt="모바일 캘린더 일간"> | <img src="docs/images/mobile-dark.png" width="260" alt="모바일 다크 모드"> |

같은 위젯 트리가 폭에 따라 다르게 접힌다. 지원 하한인 **360px**은 추측이 아니라
측정값이다 — 2020~2060년 492개 월/연 라벨을 실제 폰트로 재서 AppBar 슬롯에
들어가는지 테스트가 단정한다([근거](docs/decisions/2026-10-22-calendar-view.md)).

---

## 무엇을 만들었나

보드를 만들고, 태스크를 6단계 상태(`backlog` → `ready` → `inProgress` → `inReview`
→ `done` / `fix`)로 끌어 옮기는 칸반 앱이다. 로그인한 사용자별로 Firestore에
저장되고, 실시간 스트림으로 동기화된다.

- **칸반 보드** — 드래그 앤 드롭으로 상태 이동, 가장자리 자동 스크롤, 삭제 Undo
- **캘린더 뷰** — 월/주/일 3모드, 태스크를 기간 막대로 배치, 미배치 태스크 시트
- **날짜 범위 필터 · 보드별 색 필터** — 지금 보이는 태스크 수를 함께 표시
- **반응형** — 지원 최소 폭 **360px**(측정 근거는 [결정 기록](docs/decisions/2026-10-22-calendar-view.md) 8번)
- **다크 모드**

---

## 공식 Flutter 아키텍처란

정본은 Flutter 팀의 [App architecture guide](https://docs.flutter.dev/app-architecture/guide)
이고, 그것을 실제 앱으로 구현한 참조물이
[compass_app](https://github.com/flutter/samples/tree/main/compass_app)이다. 이
브랜치는 둘을 **재해석하지 않고 그대로 따라간** 결과다.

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
3. **Service는 상태가 없다.** SDK/엔드포인트 하나를 감싸는 가장 얇은 층이고,
   도메인 모델을 모른다. SDK의 모양(Firestore 스냅샷 등)을 도메인 모델로
   바꾸는 것은 Repository의 일이다.
4. **Domain 레이어는 선택이다.** 가이드 자신이 "optional"이라고 적는다.
   UseCase는 제 몫을 증명할 때만 만든다 — ViewModel 하나에서만 쓰이고 복잡하지도
   않은 로직을 UseCase로 빼는 것은 파일만 늘리는 일이다.

### Clean FSD와 무엇이 다른가

이 저장소가 원래 쓰던 Clean FSD는 **기능별 세로 절단**(`features/<이름>/`) 안에
레이어를 다시 냈고, 공개 면을 피처 배럴 하나로 좁혔다. 공식 구조는 반대로
**레이어 우선**(`data/` · `domain/` · `ui/`)이고, 기능은 각 레이어 안의
디렉터리로만 나타난다 — `ui/kanban/`, `data/repositories/task/`처럼.

바뀐 것은 디렉터리 모양만이 아니다. 캡슐화의 단위가 **피처 배럴**에서
**Repository의 추상 타입**으로 옮겨갔다. 숨기는 대상이 "피처의 내부 파일"이
아니라 "데이터가 어디서 오는가"가 된다.

---

## 칸반 보드에 어떻게 적용했나

```
lib/
├─ main.dart                  runApp(MultiProvider) + MyApp              1파일
├─ config/
│   └─ dependencies.dart      단일 DI 지점. 구현체를 아는 유일한 파일    1파일
├─ data/                                                               12파일
│   ├─ services/              상태 없는 SDK 래퍼 + model/ 매퍼
│   └─ repositories/{auth,board,task}/   추상 + Firebase 구현
├─ domain/                                                             13파일
│   ├─ models/{auth,board,calendar,filter,task}/   순수 Dart
│   └─ use_cases/{board,calendar,task}/            셋뿐이다
├─ routing/                   router.dart · routes.dart                 2파일
├─ ui/                                                                 46파일
│   ├─ core/{themes,ui}/      화면들이 공유하는 위젯·테마
│   └─ {board_list,calendar,kanban,login}/{view_models,widgets}/
└─ utils/                     result · command · dates · app_error      4파일
```

- **화면은 넷**(`board_list` · `calendar` · `kanban` · `login`)이고 각자
  ViewModel 하나를 갖는다. 다섯 번째 ViewModel인 `ThemeViewModel`은 앱 전체가
  하나를 공유하므로 화면이 아니라 `config/dependencies.dart`에서 만든다.
  (`ChangeNotifier`를 상속하는 다른 둘은 ViewModel이 아니다 — `utils/command.dart`의
  `Command<T>`와, `refreshListenable`에 꽂히는 `AuthRepository`다.)
- **Repository는 셋**(`auth` · `board` · `task`). 각각 추상 클래스와
  `*RepositoryFirebase` 구현 둘로 되어 있고, 소비자가 보는 타입은 추상 쪽뿐이다.
- **UseCase는 셋뿐이다.** 공식 가이드가 "선택"이라 한 레이어를 격식으로 채우지
  않았다. 셋 각각이 제 몫을 적어 두고 있다 —
  `DeleteBoardWithTasksUseCase`(Repository 둘을 걸친다),
  `CalendarRowsUseCase`(계산이 지나치게 복잡하다),
  `VisibleTasksUseCase`(화면 둘이 같은 필터링을 쓴다).
- **배선은 `config/dependencies.dart` 한 파일이다.** `providersFirebase()`가
  Services → Repositories → UseCases → 앱 전역 UI 상태 순으로 목록을 만들고,
  위젯 트리 어디에서도 `new`로 Repository를 만들지 않는다. UseCase는
  compass_app처럼 `lazy: true`다.
- `data/services/firebase_options.dart`는 `flutterfire` 산출물인데 위 79파일에
  포함돼 있다(아키텍처 테스트는 이 파일을 생성물로 보고 스캔에서 뺀다).

---

## 규칙을 테스트가 강제한다

**이 저장소에서 가장 중요한 파일은 `test/architecture/dependency_rule_test.dart`다.**
아키텍처 규칙은 보통 README에 적히고 리뷰에서 잊힌다. 아래 규칙들은 이 레포의
레이어 이름과 파일 이름 규약에 묶여 있어 범용 린터로 표현하기 어려웠다. 그래서
`lib/` 전체의 `import`/`export`를 파싱해 규칙을 검사하는 테스트를 직접 뒀다.

### 방향·경계 규칙 열 개

| # | 규칙 | 막는 것 |
|---|---|---|
| 1 | `ui/`는 `data/services/`를 import하지 않는다 | ViewModel이 SDK의 모양을 직접 보는 것 |
| 2 | `domain/`은 바깥 레이어를 import하지 않는다 (허용: `domain/`·`utils/`·`data/repositories/`) | 도메인이 UI·라우팅·DI를 아는 것 |
| 3 | Repository들은 서로를 모른다 | 두 Repository가 한 덩어리가 되는 것 |
| 4 | `ui/`의 화면 단위는 서로를 모른다 (`ui/core/`만 공유) | View ↔ ViewModel 1:1이 깨지는 것, 라우트 둘의 몰래 결합 |
| 5 | `*RepositoryFirebase`를 아는 파일은 `config/dependencies.dart` 하나다 | 구현체를 직접 `new` 하는 자리가 생기는 것 |
| 6 | `data/`와 `domain/`은 `package:provider`를 모른다 | 전송·도메인이 DI 컨테이너에 묶이는 것 |
| 7 | `utils/`는 어느 레이어도 모른다 | 바닥이 천장을 참조하는 것 |
| 8 | `domain/`은 Flutter에 **전이적으로도** 의존하지 않는다 | 한 파일만 끼워 우회하는 것 |
| 9 | `domain/`은 Firebase SDK에 **전이적으로도** 닿지 않는다 | `utils/app_error.dart`의 `firebase_core` 예외를 타고 새는 것 |
| 10 | Firebase SDK import는 `data/`에만 (디렉터리별 패키지 허용 맵) | 도메인·UI에 SDK가 침투하는 것 |

규칙 8·9가 **전이적**인 데는 사연이 있다. `ui/core/ui/dates.dart`가
`DateUtils.dateOnly` 한 줄 때문에 `package:flutter/material.dart`를 import하고
있었고, 그래서 `domain/`이 그 파일을 쓸 수 없었다. 결과는 주 시작 공식
`day - (weekday % 7)`의 **삼중 복제**였다. 직접 import만 보는 규칙은 누군가
`utils/dates.dart`에 `package:flutter` 한 줄을 넣는 경로를 못 본다 — 그러면
도메인이 간접적으로 위젯 패키지에 묶이는데 아무것도 빨개지지 않는다. 그래서
import 간선을 따라가며 **닿는 파일 전부**를 본다.

### 메타 규칙 네 개 — 공허한 초록을 막는다

위 규칙은 전부 "위반 0개면 통과"다. 그래서 **선택자가 아무것도 못 고르면 통과해
버린다.** 분류기가 조용히 고장 나거나 코드가 다른 디렉터리로 옮겨가면, 테스트는
영원히 초록인데 규칙은 하나도 지켜지지 않는 상태가 된다. 그냥 가상의 위험이
아니다 — Clean FSD에서 공식 구조로 넘어오며 여섯 규칙이 정확히 그렇게 죽었다.

- **`lib/`가 비어 있지 않다.**
- **`lib/` 최상위 레이어가 알려진 집합을 벗어나지 않는다**
  (`config` `data` `domain` `routing` `ui` `utils`). 레이어가 늘어나는 것 자체를
  실패로 만들어, 레이어를 추가할 때 그것을 검사하는 규칙도 같이 추가하게 한다.
- **분류기 자체 테스트 둘.** `ui/` 바로 아래의 느슨한 `.dart` 파일을 화면
  단위로, `data/repositories/` 바로 아래의 느슨한 파일을 Repository로
  오분류하지 않는지 하드코딩된 경로 표로 검사한다. 오분류하면 그 파일의 import
  줄이 **존재하지 않는 간선**으로 둔갑해 격리 검사를 오염시킨다.

그리고 **열 개 규칙 전부가 각자 비공허성 가드를 들고 있다.** 최소한
"스캔한 파일이 0개가 아니다"를 단정하고, 그걸로 모자란 규칙은 더 든다.

- 규칙 1: `data/services/`가 비어 있지 않다 — 금지할 대상이 없으면 위반될 수조차 없다
- 규칙 3: Repository 디렉터리가 둘 이상이다 — 하나면 "서로"가 없다
- 규칙 4: 화면 단위가 둘 이상이고, 같은 화면 간선과 `widgets/ → 자기 화면의 view_models/` 간선을 **실제로 봤다**
- 규칙 5: 구현체 파일이 존재하고, `config/dependencies.dart`가 그 이름을 적으며 그 파일을 import한다
- 규칙 6: `lib/` 안에 `package:provider`를 import하는 파일이 실제로 있다
- 규칙 10: 허용 목록의 **모든** 항목이 실제로 쓰이고 있다 — 가리키는 곳 없는
  예외는 다음 사람에게 "여기서는 SDK를 써도 된다"고 거짓으로 말한다

마지막 가드는 실제로 썩은 예외를 하나 잡았다. 옛 `shared/error` 예외가
`utils/`로 옮겨가며 한동안 가리키는 곳 없이 남아 있었다.

---

## 이행하며 드러난 것

아키텍처를 갈아끼운 것이 값을 했는지는 **버그를 잡았는가**로 판단했다. 이행
과정에서 드러난 것 중 사용자에게 보이던 결함 넷을 적는다.

**1. 속도 제한에 걸린 인증 메일이 성공한 로그인을 실패로 바꿨다.**
`AuthRepository`를 쓰면서 발견했다. 옛 `FirebaseUserService`는 로그인에 딸린
자동 인증 메일 발송을 `try` 블록 **안**에 두고 있었다. 그래서 메일이
`too-many-requests`로 막히면 **자격이 맞는 로그인이 실패로 나갔다.** 그 순간
SDK는 이미 사용자를 로그인시켜 놓았으므로 화면 문구와 실제 상태가 어긋난다.
지금은 딸린 메일 발송이 결과를 바꾸지 않는다 — 사용자가 직접 누르는 재전송만
실패를 돌려준다.

**2. 라우터의 리다이렉트 계약을 보는 테스트가 아예 없었다.**
라우터가 Riverpod provider였던 탓에 생성 시점에 Repository를 건넬 길이 없었고,
그래서 `MyApp`이 `AuthRepository`에 손으로 리스너를 달아 `router.refresh()`를
부르고 있었다. compass_app처럼 라우터를 Repository를 받는 최상위 함수로 바꾸니
그 선이 `refreshListenable: authRepository` 한 줄이 됐다 — `AuthRepository`를
`ChangeNotifier`로 둔 이유가 이것이다. 손으로 잇던 리스너와 그것 때문에 있었던
`ConsumerStatefulWidget`이 함께 사라졌고, 그 자리에 리다이렉트 계약을 다섯 가지로
못 박는 `test/routing/router_test.dart`가 생겼다.

**3. 주 시작 공식이 세 곳에 복제돼 있었다.**
`startOfWeek` · `monthWeekRows` · `CalendarRowsUseCase._startOfWeek`가 같은
`day - (weekday % 7)`을 각자 들고 있었다. 세 식이 어긋나면 예외도 빨간 테스트도
없이 **달력이 조용히 틀린 주를 그린다**(week 뷰와 month 뷰의 줄 경계가 맞지
않는다). `DateUtils.dateOnly` 한 줄을 직접 적어 Flutter 의존을 끊고 순수
헬퍼 전부를 `lib/utils/dates.dart` 한 벌로 모았다. 그리고 그 전제를 규칙 8로
못 박았다.

**4. DST 구간에서 달력 줄이 하루를 잃는 단정.**
`row.end.difference(row.start).inDays`는 **경과 시간**(정확히 N×24시간)을 세므로
구간에 일광절약시각 전환이 끼면 23시간이 나와 내림으로 하루를 잃는다. 입력
`anchor = 2026-02-15`가 만드는 월간 그리드는 3월 14일까지 뻗고, 미국 DST 시작인
3월 8일을 품은 줄에서 6이 아니라 5가 나왔다. **프로덕션 코드는 옳았고 틀린 것은
단정 쪽이었다** — 그래서 그 커밋은 테스트만 건드린다. 이 기계의 호스트 타임존이
`Asia/Seoul`(DST 없음)이라 기본 실행으로는 구조적으로 영원히 안 보이던 실패다.

**덧붙여, DI 목록의 구멍 하나.** 어느 중간 단계에서 `CalendarRowsUseCase`가
provider 목록에서 빠졌는데도 `analyze`·`test`가 전부 초록이었다. 라우트의
`context.read()`는 타입 추론으로 조용히 컴파일되고, 화면 테스트는 ViewModel을
손으로 만들어 넣으니 DI 목록을 보지 않기 때문이었다. 지금은
`test/config/dependencies_test.dart`가 가짜 SDK를 끼운 뒤 **그래프 전체가 실제로
풀리는지**를 단정한다 — 목록에서 한 줄을 빼면 빨개진다.

---

## 이 이행으로 잃은 것

**이행은 공짜가 아니었다.** 아래 넷은 전부 **잃은 것**이고, 정리가 아니다.
그중 2번은 사용자에게 바로 보이는 기능 후퇴다.

### 1. `AppError`의 컴파일 타임 강제가 끊겼다

`lib/utils/app_error.dart`는 살아남았고 `sealed class AppError implements
Exception`도 그대로다. `ui/core/ui/error_feedback.dart`의 `errorMessage`는
여전히 `default` 없는 `switch`이므로, **`AppError`의 하위 타입을 새로 추가하면
그 `switch`가 컴파일 에러를 낸다.** 거기까지는 그대로 남았다.

끊긴 것은 **실패와 `AppError` 사이의 타입 수준 연결**이다. 옛
`Result<S, AppError>`는 실패 채널 자체가 `AppError`였다 — 실패를 다루는 코드는
손에 `AppError`를 들고 있었고, 컴파일러가 그것을 문구 `switch`로 밀어 넣었다.
공식 `Result<T>`의 `Error`는 **맨 `Exception`**을 담는다. 그래서

- `Result.error(아무 Exception)`이 그냥 컴파일된다. 실패가 `AppError`를
  **거치지 않아도** 된다.
- UI는 아홉 개 파일 열여섯 자리에서 `toAppError(error, ...)`를 **손으로** 부른다.
  새 호출부에서 그 한 줄을 빠뜨려도 컴파일은 통과하고, 사용자는 원인별 문구
  대신 `Exception`의 `toString()`을 보거나 아무것도 못 본다.
- 그 열여섯 자리는 전부 `StackTrace.empty`를 넘긴다. `Unexpected`가 "원본과
  스택을 반드시 들고 간다"던 약속이 UI 경계에서는 지켜지지 않는다 — 원본
  스택은 `data/`의 `reportError`가 남긴 로그에만 있다.

요약하면, `AppError` **안에서의** 전수 검사는 남았고 `AppError`로 **들어가는**
강제가 사라졌다.

### 2. 재시도 정책이 삭제됐다 — 기능 후퇴다

`lib/app/retry_policy.dart`는 Riverpod 3의 `defaultRetry`를 덮어써서 일시적
Firestore 실패(`unavailable` · `deadline-exceeded`)를 **3회**(200+400+800ms =
1.4초) 자동 재시도하고 있었다. `provider`에는 대응물이 없고 **다시 구현하지
않았다.** 그래서 지금은 일시적 네트워크 끊김의 자동 복구가 **전혀 없다** —
첫 실패에서 바로 에러 화면이다. 파일과 테스트 3개를 함께 지웠다.

재구현할 자리는 Repository 내부이고 `main.dart`에 그 메모를 남겼다. 거기서라면
영구적 실패(`permission-denied`)를 재시도 대상에서 빼는 구분까지 할 수 있어
옛 정책보다 나을 것이다. 다만 **지금은 없다.**

### 3. Riverpod 코드젠 · `family` · `autoDispose`가 없다

- **구독을 손으로 끊는다.** 옛 `ref.onDispose(subscription.cancel)`의 자리가
  각 ViewModel의 `dispose()` 안에 직접 적힌 `_subscription.cancel()`이 됐다
  (`KanbanViewModel` · `BoardListViewModel` · `CalendarViewModel` 셋).
  `autoDispose`가 자동으로 하던 일이고, 지금은 세 자리에서 사람이 기억해야 한다.
- **`dispose` 뒤의 `notifyListeners`를 손으로 막는다.** 세 ViewModel이 전부
  `bool _disposed` 플래그를 들고 있다. 화면을 떠난 뒤 끝나는 `load()`의 Future가
  dispose된 `ChangeNotifier`를 건드리면 터지기 때문이다.
- **`family` 인자가 생성자 인자로 바뀌었다.** `boardId` 같은 라우트 파라미터를
  ViewModel 생성자로 넘기고, 그 조립을 `routing/router.dart`가 한다.
- **Riverpod 생성 파일이 전부 사라졌다.** 커밋된 생성 코드는 이제 9파일이다 —
  `freezed`/`json_serializable` 산출물 6개와 `flutter_gen` 산출물 3개.

### 4. 린트 한 겹이 사라졌다

`riverpod_lint`와 그 실행기 `custom_lint`가 빠졌다. `custom_lint`는
`analysis_options.yaml`에 등록된 적이 없고 이 저장소에 자체 lint 플러그인도
없어서 유일한 소비자가 `riverpod_lint`였다. **정적 분석은 이제
`flutter analyze` 한 겹뿐이다.**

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

**세 번째**(`TZ=America/New_York`)는 중복이 아니다. 이 기계의 호스트 타임존은
`Asia/Seoul`이고 **한국에는 일광절약시각 전환이 없다.** 그래서 날짜 산술이 DST
전환 구간을 넘을 때만 드러나는 버그는 기본 타임존 실행으로는 **구조적으로 영원히
안 보인다.** 캘린더 작업 중 `startOfWeek`/`addDays`/`monthWeekRows`가 정확히 이
방식으로 깨져 있었는데 서울 타임존에서는 초록이었고, 이 이행 중에도 달력 줄
길이 단정 하나가 같은 이유로 터졌다(위 "이행하며 드러난 것" 4번).

**네 번째**는 `@freezed`/`@JsonSerializable` 선언이나 `assets/`를 고친 뒤 커밋
전에 돌린다 — 커밋된 생성 파일 9개(`freezed`/`json_serializable` 6 +
`flutter_gen` 3)가 낡았는지 잡는 유일한 수단이다. 이 버전의 `build_runner`에는
`--delete-conflicting-outputs` 플래그가 **없다.**

Firebase 설정을 다시 생성해야 하면 출력 경로를 붙인다 —
`firebase_options.dart`는 `lib/`가 아니라 `lib/data/services/` 아래 있다
(`firebase.json`의 `flutter.platforms.dart` 키도 이 경로를 가리킨다).

```bash
flutterfire configure --out=lib/data/services/firebase_options.dart
```

---

## 배포

Firebase 프로젝트는 `.firebaserc`에 박혀 있다(`hardy-kanban-board`). 그래서
아래 명령들은 `--project` 없이 돈다.

### Firestore — 규칙과 인덱스

```bash
# 규칙 테스트부터. 에뮬레이터를 띄우고 29개를 돌린다.
./firestore_rules_test/run.sh

firebase deploy --only firestore
```

`firestore.rules`가 **이 앱의 유일한 방어선이다.** 클라이언트의 `ownerId`
필터는 쿼리를 좁힐 뿐이고, 누구든 REST로 직접 요청을 만들 수 있다. 규칙을
고쳤으면 배포 전에 반드시 위 테스트를 돌린다.

`firestore.indexes.json`은 **지우지 마라.** 보드 목록(`ownerId` + `createdAt`)과
칸반(`ownerId` + `boardId` + `createdAt`)이 복합 인덱스를 요구한다. 이 파일이
없으면 콘솔에서 손으로 만든 인덱스가 저장소 어디에도 남지 않고, 프로젝트를
다시 만드는 순간 두 화면이 `failed-precondition`으로 죽는다. 콘솔에서 인덱스를
추가했다면 다시 받아 적는다:

```bash
firebase firestore:indexes > firestore.indexes.json
```

### 웹 — Firebase Hosting

```bash
~/fvm/versions/3.41.8/bin/flutter build web --release
firebase deploy --only hosting
```

보안 헤더와 캐시 정책은 `firebase.json`의 `hosting.headers`에 있다. 기본은
`no-cache`이고 해시가 박힌 경로(`/canvaskit/**`, `/assets/**`, `/icons/**`)만
길게 캐시한다 — `index.html`에만 `no-cache`를 걸면 `/`나 딥링크에는 그 규칙이
붙지 않아(헤더는 원래 요청 경로로 매칭된다) 옛 번들이 한 시간 동안 남는다.

CSP의 `script-src`에 `'unsafe-inline'`이 남아 있는 이유는
[`docs/decisions/2026-11-16-web-csp.md`](docs/decisions/2026-11-16-web-csp.md)에
적어 뒀다.

### Android — 릴리스 서명

`android/key.properties`와 키스토어는 **저장소에 없다**(`.gitignore` 참고).
처음 빌드하는 기계라면 `android/key.properties.example`을 복사해 채운다.

```bash
cp android/key.properties.example android/key.properties
chmod 600 android/key.properties
~/fvm/versions/3.41.8/bin/flutter build appbundle --release
```

`key.properties`가 없으면 릴리스 빌드는 **디버그 키로 넘어가지 않고 실패한다**
(`android/app/build.gradle.kts`가 `GradleException`을 던진다). 디버그 키로 서명된
앱은 누구나 같은 키로 업데이트를 밀어 넣을 수 있어서, 조용히 통과하는 쪽이
훨씬 위험하다.

키스토어 파일과 `key.properties`는 **따로 백업한다.** 잃어버리면 같은 패키지
이름으로 업데이트를 영원히 올릴 수 없다.

---

## 설계 출처

이 브랜치의 정본은 Flutter 팀 문서와 공식 샘플이다. 재해석하지 않고 그대로
따라가는 것이 이 비교군의 목적이다.

- [Flutter App architecture guide](https://docs.flutter.dev/app-architecture/guide)
  — 레이어 정의, UI/Data 레이어와 선택적 Domain 레이어, Repository·Service의 책임
- [Architecture case study](https://docs.flutter.dev/app-architecture/case-study)
  — compass_app을 따라가며 쓴 해설
- [compass_app](https://github.com/flutter/samples/tree/main/compass_app)
  — 참조 구현. `utils/result.dart`·`utils/command.dart`,
  `config/dependencies.dart`, `routing/routes.dart`의 모양이 전부 여기서 왔다

`lib/utils/result.dart`와 `lib/utils/command.dart`는 compass_app의 같은 파일을
출처 주석과 함께 그대로 가져온 것이다.

---

## 더 읽을거리

- [공식 아키텍처 이행 결정 기록](docs/decisions/2026-11-12-official-architecture-migration.md)
  — 갈림길 셋, strangler 순서, 비용과 수익, 테스트 수 궤적
- [캘린더 뷰 결정 기록](docs/decisions/2026-10-22-calendar-view.md) — 반응형 임계치,
  색 대비 48조합 측정, AppBar 슬롯 공식 `W − 192` 등 측정값과 재현 명령
