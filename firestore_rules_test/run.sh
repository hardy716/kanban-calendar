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
# firebase CLI는 **실제 에뮬레이터(Java)를 자식으로** 띄운다. 부모만 죽이면
# 자식이 살아남아 8080을 계속 잡는다 — 실제로 이 스크립트는 그렇게 두 번
# 샜고, 남은 에뮬레이터가 다음 실행을 조용히 오염시켰다(아래 트랩 주석 참고).
#
# 포트를 잡고 있는 아무 프로세스나 죽이지는 않는다. 명령줄에 firestore
# 에뮬레이터임이 드러나는 것만 고른다 — 8080은 흔한 포트라, 사용자가 거기
# 띄워 둔 다른 서버를 우리가 꺼서는 안 된다.
cleanup() {
  pkill -P "$EMU" 2>/dev/null || true
  kill "$EMU" 2>/dev/null || true
  wait "$EMU" 2>/dev/null || true

  local port="${FIRESTORE_EMULATOR_HOST##*:}"
  local pid
  for pid in $(lsof -ti:"$port" 2>/dev/null || true); do
    case "$(ps -o command= -p "$pid" 2>/dev/null)" in
      *firestore*|*firebase*) kill -9 "$pid" 2>/dev/null || true ;;
    esac
  done
}
# EXIT만으로는 부족하다. bash는 **잡지 않은 시그널**로 죽을 때 EXIT 트랩을
# 돌리지 않으므로, Ctrl-C(INT)나 타임아웃(TERM), 터미널 종료(HUP)로 끊기면
# 에뮬레이터가 8080에 그대로 남는다. 그게 왜 위험하냐면 — 다음 실행의
# `firebase emulators:start`는 포트 바인딩에 실패하는데, 아래 대기 루프는
# **남아 있던 에뮬레이터의 응답**을 보고 통과한다. 그러면 테스트가 어느
# 에뮬레이터의 어떤 규칙을 상대하는지 알 수 없게 된다. 실제로 그 상태를
# 두 번 겪었다.
trap cleanup EXIT INT TERM HUP

echo "에뮬레이터 기동 대기..."
for _ in $(seq 1 60); do
  curl -s "http://$FIRESTORE_EMULATOR_HOST" >/dev/null 2>&1 && break
  sleep 1
done
curl -s "http://$FIRESTORE_EMULATOR_HOST" >/dev/null 2>&1 || {
  echo "!! 에뮬레이터가 뜨지 않았다 — emulator.log 참고"; tail -20 emulator.log; exit 1
}

node --test rules.test.mjs
