#!/bin/bash
# 에뮬레이터를 띄우고 규칙 테스트를 돌린다.
#
# `firebase emulators:exec "node --test ..."`를 쓰지 않는 이유: firebase CLI는
# pkg로 묶인 바이너리라 자기 안에 Node를 들고 있고, 그 Node가 `--test`를
# 모듈 경로로 읽어 터진다. 에뮬레이터만 띄우고 테스트는 시스템 Node로 돌린다.
set -euo pipefail
cd "$(dirname "$0")"

# 에뮬레이터는 JDK 11+를 요구한다. 이 머신은 JAVA_HOME이 Java 8(애플릿
# 플러그인)로 **이미 잡혀 있어서** `${JAVA_HOME:=...}` 꼴의 기본값은 먹지
# 않는다 — 덮어써야 한다. Android Studio가 번들한 JDK 21을 기본으로 쓰고,
# 다른 JDK를 쓰려면 KANBAN_JDK로 넘긴다.
JDK="${KANBAN_JDK:-/Applications/Android Studio.app/Contents/jbr/Contents/Home}"
if [ ! -x "$JDK/bin/java" ]; then
  echo "!! JDK 11+를 찾지 못했다: $JDK"
  echo "   KANBAN_JDK=<경로> 로 지정해라."
  exit 1
fi
export JAVA_HOME="$JDK"
# firebase CLI는 PATH의 java를 본다 — JAVA_HOME만으로는 부족하다.
export PATH="$JAVA_HOME/bin:$PATH"
export FIRESTORE_EMULATOR_HOST=127.0.0.1:8080

firebase emulators:start --only firestore --project kanban-rules-test \
  > emulator.log 2>&1 &
EMU=$!
cleanup() { kill "$EMU" 2>/dev/null || true; wait "$EMU" 2>/dev/null || true; }
trap cleanup EXIT

echo "에뮬레이터 기동 대기..."
for _ in $(seq 1 60); do
  curl -s "http://$FIRESTORE_EMULATOR_HOST" >/dev/null 2>&1 && break
  sleep 1
done
curl -s "http://$FIRESTORE_EMULATOR_HOST" >/dev/null 2>&1 || {
  echo "!! 에뮬레이터가 뜨지 않았다 — emulator.log 참고"; tail -20 emulator.log; exit 1
}

node --test rules.test.mjs
