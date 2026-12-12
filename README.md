<h1 align="center">Kanban Calendar</h1>

<p align="center">
  칸반 보드와 캘린더가 <b>하나의 태스크</b>를 공유하는 할 일 관리 앱
</p>

<p align="center">
  <a href="https://apps.apple.com/app/id6837627286"><img alt="App Store" src="https://img.shields.io/itunes/v/6837627286?label=App%20Store&color=0D96F6&logo=apple&logoColor=white"></a>
  <a href="https://play.google.com/store/apps/details?id=com.hardy.kanbanboard"><img alt="Google Play" src="https://img.shields.io/badge/Google%20Play-%EC%84%A4%EC%B9%98-01875F?logo=googleplay&logoColor=white"></a>
  <img alt="Platform" src="https://img.shields.io/badge/platform-iOS%20%7C%20macOS%20%7C%20Android%20%7C%20Windows%20%7C%20Web-blue">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white">
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/badge/license-Apache--2.0-green"></a>
</p>

<p align="center">
  <a href="https://apps.apple.com/app/id6837627286"><b>App Store에서 받기</b></a>
  &nbsp;·&nbsp;
  <a href="https://play.google.com/store/apps/details?id=com.hardy.kanbanboard"><b>Google Play에서 받기</b></a>
  &nbsp;·&nbsp;
  <a href="https://hardy-kanban-board.web.app"><b>웹에서 바로 쓰기</b></a>
  &nbsp;·&nbsp;
  <a href="https://hardy-kanban-demo.web.app"><b>가입 없이 체험</b></a>
</p>

---

작업 단계는 칸반 보드로, 전체 일정은 캘린더로 — 두 도구를 따로 쓰며 같은 일을
두 번 적던 워크플로우를 하나로 합쳤습니다.

태스크를 한 번 저장하면 칸반 칼럼에는 **현재 진행 상태**로, 캘린더에는 시작일부터
마감일까지의 **기간 막대**로 동시에 나타납니다. 한쪽에서 바꾼 내용은 다른 쪽에
즉시 반영되고, 계정에 로그인한 모든 기기에서 실시간으로 동기화됩니다.

## 화면

### 칸반 보드

![칸반 보드](docs/images/desktop-kanban.png)

### 캘린더 — 월간 뷰

![캘린더 월간 뷰](docs/images/web-calendar.png)

### 모바일

| 칸반 | 캘린더 · 일간 | 라이트 모드 |
|:-:|:-:|:-:|
| <img src="docs/images/mobile-kanban.png" width="260" alt="모바일 칸반"> | <img src="docs/images/mobile-calendar.png" width="260" alt="모바일 캘린더 일간"> | <img src="docs/images/mobile-light.png" width="260" alt="모바일 라이트 모드"> |

## 주요 기능

- **하나의 태스크, 두 가지 시점** — 칸반 칼럼의 진행 상태와 캘린더의 기간 막대가
  같은 데이터를 바라봅니다. 어느 쪽에서 수정해도 반대쪽에 바로 반영됩니다.
- **6단계 칸반** — `백로그` · `준비` · `진행 중` · `리뷰 중` · `완료` · `수정`
  칼럼 사이를 드래그로 옮깁니다. 데스크톱은 즉시 드래그, 터치 환경은 길게 누르기로
  시작하며 보드 가장자리에서는 자동으로 스크롤됩니다.
- **월 · 주 · 일 캘린더** — 여러 보드의 태스크를 한 화면에서 보고 보드 색상으로
  필터링합니다. 기간이 겹치는 막대는 서로 가리지 않도록 자동 배치됩니다.
- **실수 되돌리기** — 카드를 삭제하면 하단 스낵바에서 되돌릴 수 있고, 복구된
  카드는 원래 ID를 그대로 유지합니다.
- **반응형 레이아웃** — 창을 좁히면 가로 칸반 보드가 접을 수 있는 세로 스택으로
  전환됩니다. 최소 360px 너비까지 지원합니다.
- **한국어 · 영어, 다크 모드** — 앱 안에서 즉시 전환하고 기기에 저장됩니다.
- **계정 관리** — 이메일 인증 가입, 비밀번호 재설정과 변경, 계정 전환,
  회원 탈퇴를 앱 안에서 모두 처리합니다.

## 설치

| 플랫폼 | 상태 | 최소 버전 | 받는 곳 |
|---|---|---|---|
| iOS | 출시 | iOS 13.0 | [App Store](https://apps.apple.com/app/id6837627286) |
| macOS | 출시 | macOS 12.0 | [App Store](https://apps.apple.com/app/id6837627286) |
| Web | 운영 중 | 최신 브라우저 | [hardy-kanban-board.web.app](https://hardy-kanban-board.web.app) |
| Android | 출시 | Android 7.0 (API 24) | [Google Play](https://play.google.com/store/apps/details?id=com.hardy.kanbanboard) |
| Windows | 출시 준비 | Windows 10 (64비트) | 첫 릴리스 대기 |

iOS와 macOS는 하나의 App Store 등재를 공유합니다. Windows는 스토어를 거치지 않는
직접 배포라 코드 서명이 없어 첫 실행에서 SmartScreen 경고가 뜹니다 — zip을 푸는
위치부터 경고를 넘기는 방법까지 [설치 안내](https://hardy-kanban-board.web.app/install.html)에
정리해 뒀습니다.

## 가입 없이 체험하기

[hardy-kanban-demo.web.app](https://hardy-kanban-demo.web.app)에서 회원가입 없이
초기 데이터가 채워진 상태로 모든 기능을 써 볼 수 있습니다. 서버와 통신하지 않는
인메모리 모드로 동작하므로 새로고침하면 초기 상태로 돌아갑니다.

## 지원 및 정책

- [앱 소개](https://hardy-kanban-board.web.app/about.html)
- [개인정보처리방침](https://hardy-kanban-board.web.app/privacy.html)
- [이용약관](https://hardy-kanban-board.web.app/terms.html)
- [계정 및 데이터 삭제 요청](https://hardy-kanban-board.web.app/delete-account.html)

버그 제보와 기능 제안은 [이슈](https://github.com/hardy716/kanban-calendar/issues)로
남겨 주세요.

---

# 개발

## 기술 스택

| 구분 | 사용 기술 |
|---|---|
| 프레임워크 | Flutter 3.50.1 · Dart 3.14.0 (SDK 제약 `^3.10.4`) |
| 상태 관리 | `provider` + `ChangeNotifier` (Flutter 공식 아키텍처 가이드) |
| 백엔드 | Firebase Authentication · Cloud Firestore |
| 라우팅 · 모델 | `go_router` · `freezed` |
| 다국어 | `gen_l10n` (ko / en, ARB 140개 키) |

## 로컬에서 실행하기

데모 모드는 Firebase 설정 없이 바로 실행됩니다.

```bash
git clone https://github.com/hardy716/kanban-calendar.git
cd kanban-calendar
flutter pub get

# 인메모리 데모 — 네트워크 통신 없음
flutter run -t lib/main_demo.dart
```

Firebase 연동 버전(`lib/main.dart`)을 실행하려면 **자신의 Firebase 프로젝트로
교체해야 합니다.**

```bash
dart pub global activate flutterfire_cli
flutterfire configure          # google-services.json · GoogleService-Info.plist · firebase_options.dart 재생성
firebase deploy --only firestore:rules,firestore:indexes
flutter run
```

> 저장소에 포함된 Firebase 설정 파일은 운영 프로젝트를 가리킵니다. 그대로 빌드하면
> 운영 백엔드에 접속하므로, 직접 쓰실 때는 반드시 자신의 프로젝트로 바꿔 주세요.
> 릴리스 서명 키는 저장소에 없습니다 — `android/key.properties.example`을 참고해
> 직접 만드셔야 합니다.

## 아키텍처

[Flutter 공식 아키텍처 가이드](https://docs.flutter.dev/app-architecture/guide)와
공식 참조 구현체
[compass_app](https://github.com/flutter/samples/tree/main/compass_app)의 구조를
따릅니다.

```
┌─ UI ─────────────────────────────────────────┐
│  View  ──watch──▶  ViewModel                 │   화면 상태 관리 및
│  (위젯)            (ChangeNotifier)           │   사용자 이벤트 처리
└──────────────────────┬───────────────────────┘
                       │
         ┌─ Domain (선택) ───────────────┐
         │  Model      순수 Dart 데이터  │   복수 Repository 조합 및
         │  UseCase    비즈니스 규칙     │   복잡한 계산 로직 분리
         └─────────────┬─────────────────┘
                       │
┌─ Data ───────────────▼───────────────────────┐
│  Repository   모델 데이터의 단일 진실 원천    │
│  Service      상태 없는 SDK/API 래퍼         │
└──────────────────────────────────────────────┘
```

- **View와 ViewModel 1:1 매핑** — 각 화면은 독립된 하나의 ViewModel만 참조하며,
  화면 간 직접 참조를 금지합니다.
- **Repository 독립성** — 각 Repository는 담당 데이터의 단일 진실 원천(SSOT)
  역할을 수행하며 서로를 참조하지 않습니다. 복수 Repository를 조율하는 작업은
  UseCase가 담당합니다.
- **Stateless Service** — 외부 SDK와 로컬 JSON을 감싸는 상태 없는 계층으로
  도메인 모델에 의존하지 않으며, 데이터 매핑은 Repository가 수행합니다.
- **선택적 Domain 레이어** — 명확한 필요성이 있는 세 가지 로직
  (`DeleteBoardWithTasksUseCase`, `CalendarRowsUseCase`, `VisibleTasksUseCase`)만
  UseCase로 분리했습니다.
- **오류 및 비동기 상태 처리** — `Result<T>`(`Ok`/`Error`)로 도메인 결과와
  인프라 오류를 분리하고, `Command` 패턴으로 비동기 실행 상태를 관리하며 중복
  실행을 방지합니다.

### 디렉터리 구성

```
lib/
├─ main.dart                  Firebase 연동 진입점 (providersFirebase)
├─ main_demo.dart             인메모리 데모 진입점 (providersLocal)
├─ config/
│   ├─ dependencies.dart      단일 DI 설정 지점 (구현체를 참조하는 유일한 파일)
│   └─ assets.dart            번들 에셋 경로 상수
├─ data/
│   ├─ services/              상태 없는 SDK 래퍼 및 model/ 매퍼
│   │   └─ local/             데모용 로컬 JSON 파싱 서비스
│   ├─ repositories/{auth,board,task,settings}/   추상 인터페이스 및 구현체
│   └─ repositories/shared/   공통 오류 분류 및 재시도 유틸리티
├─ domain/
│   ├─ models/{auth,board,calendar,filter,task}/   순수 Dart 모델
│   └─ use_cases/{board,calendar,task}/            3개 핵심 UseCase
├─ routing/                   router.dart · routes.dart
├─ ui/
│   ├─ core/localization/     ko/en ARB 파일 및 생성 코드
│   ├─ core/{themes,ui}/      테마 설정 및 전역 범용 위젯
│   ├─ account/{view_models,widgets}/   로그아웃·계정전환·비밀번호변경·탈퇴
│   ├─ settings/{view_models,widgets}/  테마·언어 상태 및 전환 UI
│   ├─ task/widgets/          칸반·캘린더 공용 태스크 편집 시트
│   └─ {board_list,calendar,kanban,login}/{view_models,widgets}/
└─ utils/                     result · command · dates · app_error
```

### 진입점 분리로 데모 환경 구성

```
lib/main.dart        → providersFirebase()   → Firebase Auth + Firestore
lib/main_demo.dart   → providersLocal()      → 인메모리 저장소 (네트워크 통신 0)
```

UI, ViewModel, 라우터, UseCase는 추상 Repository 인터페이스에만 의존합니다.
`config/dependencies.dart`에서 진입점별로 의존성 배선만 교체해 서버 통신 없는
인메모리 데모 환경을 구성했습니다. 계정 관리 기능의 노출 여부는
`AuthRepository.supportsAccountManagement` 속성으로 제어합니다.

## 검증

```bash
flutter analyze                  # error 0 · warning 0
flutter test                     # 800개
cd firestore_rules_test && npm test   # Firestore 보안 규칙 38개 (에뮬레이터)
```

### 아키텍처 테스트 (`test/architecture/dependency_rule_test.dart`)

`lib/` 전체 파일의 `import`/`export` 구문을 파싱해 아키텍처 경계를 정적 테스트로
강제합니다.

- **의존성 규칙 11개** — 레이어 간 단방향 의존성, Repository 간 격리, 화면 단위
  간 격리, `config/dependencies.dart` 외 구현체 직접 참조 금지, `domain/`의
  Flutter 및 Firebase SDK 전이적(transitive) 의존성 차단
- **메타 규칙 7개** — 미사용 파일(dead file) 검출, 분류기 무결성 검증, 규칙별
  비공허성(non-vacuity) 가드
- **환경 및 통합 검증** — 서머타임(DST) 경계 날짜 계산을 확인하기 위한
  `TZ=America/New_York` 실행, 가짜 SDK 주입 후 전체 DI 그래프 런타임 조립 검증

## 설계 출처

- [Flutter App architecture guide](https://docs.flutter.dev/app-architecture/guide)
  — 레이어 정의, Repository · Service의 책임
- [Architecture case study](https://docs.flutter.dev/app-architecture/case-study)
  — compass_app 구조 해설
- [compass_app](https://github.com/flutter/samples/tree/main/compass_app)
  — 참조 구현. `utils/result.dart`, `utils/command.dart`,
  `config/dependencies.dart`, `routing/routes.dart`의 구조가 여기서 비롯했습니다

## 라이선스

[Apache License 2.0](LICENSE) · Copyright 2025-2026 hardy716
