# Kanban Calendar

칸반 보드와 캘린더가 하나의 태스크 데이터를 공유하는 할 일 관리 애플리케이션입니다.
작업 단계를 관리하는 칸반 보드와 전체 일정을 확인하는 캘린더를 분리해 사용하던
기존 워크플로우를 하나로 통합하기 위해 개발했습니다.

하나의 태스크를 저장하면 칸반 칼럼에는 현재 진행 상태로, 캘린더에는 시작일부터
마감일까지의 기간 막대로 동시에 표시되며, 한쪽의 변경 사항이 다른 쪽에 즉시
반영됩니다. 단일 Flutter 코드베이스로 Web, Android, iOS, macOS를 빌드하며,
사용자별 데이터는 Firebase Firestore를 통해 실시간으로 동기화됩니다.

| 구분 | 링크 및 상태 |
|---|---|
| 스토어 | [App Store](https://apps.apple.com/app/id6837627286) (iOS 출시) · macOS 심사 중 · Android 비공개 테스트 중 |
| 실행 | [라이브 데모](https://hardy-kanban-demo.web.app) (가입 없이 실행) · [웹 앱](https://hardy-kanban-board.web.app) (Firebase 연동) |
| 소개 | [About 페이지](https://hardy-kanban-board.web.app/about.html) |

---

## 프로젝트 개요

| 항목 | 내용 |
|---|---|
| 기술 스택 | Flutter 3.41.8 / Dart 3.11.5 · provider(`ChangeNotifier`) · Firebase(Auth, Firestore) · go_router · freezed · `gen_l10n`(ko/en) |
| 대상 플랫폼 | Web · iOS (출시) · macOS (심사 중) · Android (비공개 테스트) |
| 코드 규모 | `lib/` 기준 104개 파일, 11,255줄 (자동 생성 코드 제외) |
| 테스트 | 총 800개 통과 (skip 0) — 아키텍처 의존성 규칙 검증 18개 포함 |
| 보안 검증 | Firestore 보안 규칙 테스트 34개 (로컬 에뮬레이터 검증) |
| 정적 분석 | `flutter analyze` 경고 0개 |

---

## 라이브 데모

[hardy-kanban-demo.web.app](https://hardy-kanban-demo.web.app)에서 별도 회원가입
없이 초기 데이터가 채워진 상태로 기능을 확인할 수 있습니다. 서버와 통신하지 않는
인메모리 구조로 동작하며, 새로고침 시 초기 상태로 복원됩니다.

- **칸반 드래그** — 카드를 다른 칼럼으로 이동 (데스크톱은 즉시 드래그, 터치
  환경은 길게 누르기 지원)
- **삭제 및 복구** — 카드 삭제 시 하단 Undo 스낵바를 통한 기존 ID 복원
- **캘린더 전환** — 상단 달력 아이콘으로 월/주/일 뷰 전환 및 보드 색상별 필터링
- **반응형 레이아웃** — 창 너비 축소 시 가로 칸반 보드가 접을 수 있는 세로
  스택으로 전환

---

## 화면 구성

하나의 위젯 트리가 화면 너비에 따라 레이아웃을 전환합니다.

### 데스크톱 — 칸반 보드

![데스크톱 칸반 보드](docs/images/desktop-kanban.png)

### 데스크톱 — 캘린더 월간 뷰

![캘린더 월간 뷰](docs/images/web-calendar.png)

### 모바일 (최소 지원 너비 360px)

| 칸반 | 캘린더 · 일간 | 라이트 모드 |
|:-:|:-:|:-:|
| <img src="docs/images/mobile-kanban.png" width="260" alt="모바일 칸반"> | <img src="docs/images/mobile-calendar.png" width="260" alt="모바일 캘린더 일간"> | <img src="docs/images/mobile-light.png" width="260" alt="모바일 라이트 모드"> |

---

## 주요 기능

- **칸반 보드** — 6단계 상태(`backlog`, `ready`, `inProgress`, `inReview`,
  `done`, `fix`) 드래그 이동, 포인터(마우스/터치) 구분 제스처 인식, 가장자리
  자동 스크롤, 삭제 취소(Undo)
- **캘린더** — 월/주/일 뷰 전환, 다중 보드 통합 조회 및 색상 필터, 미배치 태스크
  시트, 기간 막대 겹침 방지 배치(`CalendarRowsUseCase`)
- **다국어 및 테마** — 한국어/영어 실시간 전환 및 기기별 영속화 (ARB 136개 키,
  하드코딩 문자열 0개), 기기별 다크 모드 지원
- **인증 및 계정 관리** — 이메일 인증 가입, 비밀번호 재설정/변경, 계정 전환
  (새 계정 인증 성공 후 기존 세션 교체), 회원 탈퇴(데이터 선삭제 후 계정 삭제)

---

## 아키텍처

[Flutter 공식 아키텍처 가이드](https://docs.flutter.dev/app-architecture/guide)와
공식 참조 구현체인
[compass_app](https://github.com/flutter/samples/tree/main/compass_app)의 구조를
따릅니다.

### 레이어 구조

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
- **Stateless Service** — 외부 SDK 및 로컬 JSON을 감싸는 상태 없는 계층으로
  도메인 모델에 의존하지 않으며, 데이터 매핑은 Repository가 수행합니다.
- **선택적 Domain 레이어** — 명확한 필요성이 있는 세 가지 로직
  (`DeleteBoardWithTasksUseCase`, `CalendarRowsUseCase`, `VisibleTasksUseCase`)만
  UseCase로 분리했습니다.
- **오류 및 비동기 상태 처리** — `Result<T>`(`Ok`/`Error`)로 도메인 결과와
  인프라 오류를 분리하고, `Command` 패턴으로 비동기 실행 상태 관리 및 중복 실행을
  방지합니다.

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

### 진입점 분리를 통한 데모 환경 구성

```
lib/main.dart        → providersFirebase()   → Firebase Auth + Firestore
lib/main_demo.dart   → providersLocal()      → 인메모리 저장소 (네트워크 통신 0)
```

UI, ViewModel, 라우터, UseCase는 추상 Repository 인터페이스에만 의존합니다.
`config/dependencies.dart`에서 진입점별로 의존성 배선만 교체하여 서버 통신 없는
인메모리 데모 환경을 구성했습니다. 계정 관리 기능 노출 여부는
`AuthRepository.supportsAccountManagement` 속성을 통해 제어합니다.

---

## 검증 및 보안

### 자동화된 아키텍처 테스트 (`test/architecture/dependency_rule_test.dart`)

`lib/` 전체 파일의 `import`/`export` 구문을 파싱하여 아키텍처 경계 규칙을 정적
테스트로 강제합니다.

- **의존성 규칙 11개** — 레이어 간 단방향 의존성, Repository 간 격리, 화면 단위
  간 격리, `config/dependencies.dart` 외 구현체 직접 참조 금지, `domain/`의
  Flutter 및 Firebase SDK 전이적(Transitive) 의존성 차단
- **메타 규칙 7개** — 미사용 파일(Dead File) 검출, 분류기 무결성 검증, 규칙별
  비공허성(Non-vacuity) 가드 적용
- **환경 및 통합 검증** — 서머타임(DST) 경계 날짜 계산 검증을 위한
  `TZ=America/New_York` 테스트 실행, 가짜 SDK 주입 후 전체 DI 그래프 런타임
  조립 검증

### Firestore 보안 규칙

클라이언트의 `ownerId` 필터는 쿼리를 좁히는 역할만 하므로, 실제 접근 제어는
`firestore.rules`가 담당합니다.

- **소유권 불변** — 문서 생성 시 확정된 `ownerId`는 수정할 수 없습니다. 이
  제약이 없으면 자신의 문서를 수정하면서 소유자를 타인의 uid로 변경할 수
  있습니다.
- **이메일 인증 서버 재검증** — 클라이언트 검사와 별개로 규칙에서 다시
  확인합니다. Auth REST API로 미인증 계정의 토큰을 직접 발급받는 경로를
  차단합니다.
- **탈퇴 시 삭제 순서 고정** — 데이터를 먼저 삭제한 뒤 계정을 삭제합니다. 순서가
  바뀌면 토큰이 무효화되어 남은 문서를 삭제할 수 있는 주체가 사라집니다.

규칙은 로컬 에뮬레이터에 실제 요청을 전송하는 테스트 34개로 검증합니다. 단일
문서 접근뿐 아니라, Firestore가 쿼리를 문서가 아닌 **필터** 단위로 검증하는
특성까지 포함합니다.

---

## 참고 링크

### 설계 출처

- [Flutter App architecture guide](https://docs.flutter.dev/app-architecture/guide)
  — 레이어 정의, Repository·Service의 책임
- [Architecture case study](https://docs.flutter.dev/app-architecture/case-study)
  — compass_app 구조 해설
- [compass_app](https://github.com/flutter/samples/tree/main/compass_app)
  — 참조 구현. `utils/result.dart`, `utils/command.dart`,
  `config/dependencies.dart`, `routing/routes.dart`의 구조가 여기서 비롯했습니다

### 결정 기록

설계 판단의 근거와 측정값을 남긴 문서입니다.

- [공식 아키텍처 적용](docs/decisions/2026-11-12-official-architecture-migration.md)
  — 선택지 비교, 적용 순서, 비용과 효과, 테스트 수 변화
- [캘린더 뷰](docs/decisions/2026-10-22-calendar-view.md) — 반응형 임계치, 색
  대비 48조합 측정, AppBar 슬롯 공식
- [웹 CSP](docs/decisions/2026-11-16-web-csp.md) — `'unsafe-inline'`을 유지한
  이유와 검토한 대안

### 저장소 문서

- [개발과 배포](docs/development.md) — 실행·검사 명령, Firestore 규칙 배포,
  호스팅 구성, 플랫폼별 서명과 스토어 제출
- [스크린샷](docs/images/README.md) — 화면 이미지 재촬영 방법
- [스토어 등재정보](docs/store/play-listing.md) ·
  [Android 서명](docs/store/android-signing.md)
