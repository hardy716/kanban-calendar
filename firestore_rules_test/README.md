# Firestore 보안 규칙 테스트

`../firestore.rules`를 Firestore 에뮬레이터에 올리고 실제로 요청을 쏴서
허용/거부를 확인한다. 규칙은 이 앱의 **유일한 방어선**이라(클라이언트의
ownerId 필터는 쿼리를 좁힐 뿐이다) 눈으로 읽어 넘기지 않는다.

## 돌리는 법

```sh
cd firestore_rules_test
npm install
# 에뮬레이터는 JDK 11+가 필요하다. 시스템 java가 8이면 아래처럼 지정한다.
export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
npm test
```

Dart 테스트 스위트(`flutter test`)와 분리돼 있다 — 에뮬레이터와 Node가
필요해서 CI에서도 별도 잡으로 돌려야 한다.
