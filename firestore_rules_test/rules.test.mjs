// firestore.rules의 게이트.
//
// 규칙은 이 앱의 유일한 방어선이다 — 클라이언트의 ownerId 필터는 쿼리를
// 좁힐 뿐이고, 누구든 REST로 직접 요청을 만들 수 있다. 그래서 "읽어보니
// 맞다"가 아니라 실제 요청을 쏴서 확인한다.

import { readFileSync } from 'node:fs';
import { test, before, after, beforeEach, describe } from 'node:test';
import assert from 'node:assert/strict';
import {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc,
  collection, query, where, getDocs, writeBatch, serverTimestamp,
} from 'firebase/firestore';
// Plan 03 Task 3 전용 — "내 그룹 목록"은 collectionGroup('members') 쿼리로
// 찾는다. 기존 import 줄을 건드리지 않으려고 따로 뺐다(diff를 한 줄도
// 건드리지 않아야 한다는 제약).
import { collectionGroup } from 'firebase/firestore';
// Plan 03 Task 4 전용 — 가입 트랜잭션(코드 재확인 → 멤버 생성 → useCount
// 증가)을 InviteRepositoryFirebase.join()과 같은 모양으로 재현해 실제
// 규칙·실제 트랜잭션 위에서 검증한다. 같은 이유로 따로 뺐다.
import { runTransaction } from 'firebase/firestore';

const ALICE = 'alice-uid';
const BOB = 'bob-uid';

let env;

/** 이메일 인증까지 마친 사용자. 앱의 정상 사용자다. */
const verified = (uid) =>
  env.authenticatedContext(uid, { email_verified: true }).firestore();
/** 로그인은 했지만 메일 인증 전. 가입 직후가 이 상태다. */
const unverified = (uid) =>
  env.authenticatedContext(uid, { email_verified: false }).firestore();

const task = (ownerId, over = {}) => ({
  ownerId,
  title: 'a task',
  description: '',
  status: 'backlog',
  boardId: 'b1',
  createdAt: new Date(),
  ...over,
});

const board = (ownerId, over = {}) => ({
  ownerId,
  name: 'a board',
  createdAt: new Date(),
  ...over,
});

const GID = 'g1';

/** 그룹 보드. ownerId가 uid가 아니라 "group:<gid>"다 — 1.0.0의 개인 쿼리와
 *  구조적으로 불일치시키는 장치다. */
const groupBoard = (gid, over = {}) => ({
  ownerId: `group:${gid}`,
  groupId: gid,
  minRole: 'viewer',
  name: 'a group board',
  createdAt: new Date(),
  ...over,
});

const membership = (uid, gid, role) => ({
  uid, groupId: gid, role, joinedAt: new Date(),
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'kanban-rules-test',
    firestore: { rules: readFileSync('../firestore.rules', 'utf8') },
  });
});

after(async () => { await env?.cleanup(); });

beforeEach(async () => { await env.clearFirestore(); });

/** 규칙을 우회해 상태를 심는다. 읽기 경로를 쓰기 경로와 독립시키기 위함이다. */
async function seed(path, data) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), path), data);
  });
}

describe('tasks — 소유권', () => {
  test('소유자는 자기 태스크를 읽는다', async () => {
    await seed('tasks/t1', task(ALICE));
    await assertSucceeds(getDoc(doc(verified(ALICE), 'tasks/t1')));
  });

  test('남의 태스크는 읽지 못한다', async () => {
    await seed('tasks/t1', task(ALICE));
    await assertFails(getDoc(doc(verified(BOB), 'tasks/t1')));
  });

  test('남의 태스크는 지우지 못한다', async () => {
    await seed('tasks/t1', task(ALICE));
    await assertFails(deleteDoc(doc(verified(BOB), 'tasks/t1')));
  });

  test('자기 uid로 만드는 것은 된다', async () => {
    await assertSucceeds(setDoc(doc(verified(ALICE), 'tasks/t1'), task(ALICE)));
  });

  test('남의 uid로 만드는 것은 안 된다', async () => {
    await assertFails(setDoc(doc(verified(BOB), 'tasks/t1'), task(ALICE)));
  });
});

describe('tasks — ownerId 불변 (이번 수정의 핵심)', () => {
  test('소유권을 남에게 넘기는 update는 거부된다', async () => {
    // 고치기 전에는 통과했다. `allow write`가 update를 포함하는데
    // 쓰기 **전** 문서의 ownerId만 봤기 때문이다. 상대 uid만 알면 임의의
    // 문서를 남의 보드에 밀어 넣을 수 있었다.
    await seed('tasks/t1', task(ALICE));
    await assertFails(
      updateDoc(doc(verified(ALICE), 'tasks/t1'), { ownerId: BOB }),
    );
  });

  test('ownerId를 그대로 둔 update는 된다', async () => {
    await seed('tasks/t1', task(ALICE));
    await assertSucceeds(
      updateDoc(doc(verified(ALICE), 'tasks/t1'), { title: 'renamed' }),
    );
  });

  test('일부 필드만 보내는 move()도 통과한다', async () => {
    // update의 request.resource.data는 병합된 결과라, status만 보내도
    // title 검사가 기존 값으로 통과해야 한다.
    await seed('tasks/t1', task(ALICE));
    await assertSucceeds(
      updateDoc(doc(verified(ALICE), 'tasks/t1'), {
        status: 'done',
        updatedAt: new Date(),
      }),
    );
  });
});

describe('tasks — 크기 제한', () => {
  test('제목이 비면 만들 수 없다', async () => {
    await assertFails(
      setDoc(doc(verified(ALICE), 'tasks/t1'), task(ALICE, { title: '' })),
    );
  });

  test('제목이 200자를 넘으면 만들 수 없다', async () => {
    await assertFails(
      setDoc(doc(verified(ALICE), 'tasks/t1'), task(ALICE, { title: 'x'.repeat(201) })),
    );
  });

  test('200자는 된다 — 경계가 한 칸 어긋나지 않았다', async () => {
    await assertSucceeds(
      setDoc(doc(verified(ALICE), 'tasks/t1'), task(ALICE, { title: 'x'.repeat(200) })),
    );
  });

  test('update로 제목을 비울 수도 없다', async () => {
    await seed('tasks/t1', task(ALICE));
    await assertFails(updateDoc(doc(verified(ALICE), 'tasks/t1'), { title: '' }));
  });
});

describe('이메일 인증 (서버 강제)', () => {
  test('미인증 사용자는 자기 태스크도 읽지 못한다', async () => {
    // 앱의 isAuthenticated가 이미 막지만 그건 클라이언트 판단이다.
    // REST로 토큰을 직접 받아도 막혀야 한다.
    await seed('tasks/t1', task(ALICE));
    await assertFails(getDoc(doc(unverified(ALICE), 'tasks/t1')));
  });

  test('미인증 사용자는 태스크를 만들지 못한다', async () => {
    await assertFails(setDoc(doc(unverified(ALICE), 'tasks/t1'), task(ALICE)));
  });

  test('미인증 사용자는 보드를 만들지 못한다', async () => {
    await assertFails(setDoc(doc(unverified(ALICE), 'boards/b1'), board(ALICE)));
  });
});

describe('boards', () => {
  test('소유자는 읽고 쓴다', async () => {
    await seed('boards/b1', board(ALICE));
    await assertSucceeds(getDoc(doc(verified(ALICE), 'boards/b1')));
    await assertSucceeds(updateDoc(doc(verified(ALICE), 'boards/b1'), { name: 'new' }));
  });

  test('남의 보드는 못 읽는다', async () => {
    await seed('boards/b1', board(ALICE));
    await assertFails(getDoc(doc(verified(BOB), 'boards/b1')));
  });

  test('소유권을 넘기는 update는 거부된다', async () => {
    await seed('boards/b1', board(ALICE));
    await assertFails(updateDoc(doc(verified(ALICE), 'boards/b1'), { ownerId: BOB }));
  });

  test('이름이 100자를 넘으면 안 된다', async () => {
    await assertFails(
      setDoc(doc(verified(ALICE), 'boards/b1'), board(ALICE, { name: 'x'.repeat(101) })),
    );
  });
});

describe('users — 계정 부트스트랩', () => {
  /** _ensureUserDocument가 실제로 쓰는 모양. serverTimestamp를 그대로 쓴다. */
  const bootstrapDoc = (over = {}) => ({
    email: 'a@b.co',
    createdAt: serverTimestamp(),
    ...over,
  });

  test('가입 직후(미인증)에도 자기 문서를 만들 수 있다', async () => {
    // signUp()이 _ensureUserDocument를 부르는 시점은 아직 미인증이다.
    // 여기에 verified()를 걸면 가입이 깨진다.
    //
    // serverTimestamp()가 규칙의 `createdAt is timestamp`를 통과한다는 것도
    // 여기서 확인된다 — 쓰기 시점에 해석되므로 timestamp로 보인다.
    await assertSucceeds(
      setDoc(doc(unverified(ALICE), `users/${ALICE}`), bootstrapDoc()),
    );
  });

  test('email·createdAt 외의 필드가 섞이면 거절한다', async () => {
    await assertFails(
      setDoc(doc(verified(ALICE), `users/${ALICE}`),
        bootstrapDoc({ role: 'admin' })),
    );
  });

  test('createdAt이 없으면 거절한다', async () => {
    await assertFails(
      setDoc(doc(verified(ALICE), `users/${ALICE}`), { email: 'a@b.co' }),
    );
  });

  test('거대한 문자열은 거절한다 — 문서를 쓰레기통으로 쓰는 경로를 막는다', async () => {
    await assertFails(
      setDoc(doc(unverified(ALICE), `users/${ALICE}`),
        bootstrapDoc({ email: 'x'.repeat(100000) })),
    );
  });

  test('모양 제약은 쓰기에만 걸린다 — 옛 형식 문서도 읽고 지운다', async () => {
    // 이 규칙보다 먼저 만들어진 문서가 운영에 있다. 탈퇴가 깨지면 안 된다.
    await seed(`users/${ALICE}`, { email: 'a@b.co', nickname: '옛 필드' });
    await assertSucceeds(getDoc(doc(verified(ALICE), `users/${ALICE}`)));
    await assertSucceeds(deleteDoc(doc(verified(ALICE), `users/${ALICE}`)));
  });

  test('남의 사용자 문서는 읽지 못한다', async () => {
    await seed(`users/${ALICE}`, { email: 'a@b.co' });
    await assertFails(getDoc(doc(verified(BOB), `users/${ALICE}`)));
  });

  test('남의 사용자 문서에 쓰지 못한다', async () => {
    await assertFails(
      setDoc(doc(verified(BOB), `users/${ALICE}`), { email: 'hacked@x.co' }),
    );
  });

  test('자기 문서를 지울 수 있다 — 계정 탈퇴가 쓴다', async () => {
    await seed(`users/${ALICE}`, { email: 'a@b.co' });
    await assertSucceeds(deleteDoc(doc(verified(ALICE), `users/${ALICE}`)));
  });

  test('남의 사용자 문서는 지우지 못한다', async () => {
    await seed(`users/${ALICE}`, { email: 'a@b.co' });
    await assertFails(deleteDoc(doc(verified(BOB), `users/${ALICE}`)));
  });
});

// 탈퇴는 계정보다 **데이터를 먼저** 지운다. 그 순서가 규칙 때문에 강제된다는
// 것을 여기서 못 박는다 — 토큰이 사라지면 아래 삭제들이 전부 막힌다.
describe('계정 탈퇴가 지우는 것들', () => {
  test('자기 태스크를 지울 수 있다', async () => {
    await seed('tasks/t1', task(ALICE));
    await assertSucceeds(deleteDoc(doc(verified(ALICE), 'tasks/t1')));
  });

  test('자기 보드를 지울 수 있다', async () => {
    await seed('boards/b1', board(ALICE));
    await assertSucceeds(deleteDoc(doc(verified(ALICE), 'boards/b1')));
  });

  test('비로그인은 남은 데이터를 지우지 못한다 — 계정을 먼저 지우면 안 되는 이유다',
    async () => {
      await seed('tasks/t1', task(ALICE));
      await seed('boards/b1', board(ALICE));
      const anon = env.unauthenticatedContext().firestore();
      await assertFails(deleteDoc(doc(anon, 'tasks/t1')));
      await assertFails(deleteDoc(doc(anon, 'boards/b1')));
    });
});

// `deleteByOwner`는 단일 문서가 아니라 **컬렉션 쿼리**로 모아 배치로 지운다.
// Firestore는 쿼리를 문서가 아니라 **필터**로 검증하므로, ownerId 동등 필터가
// 빠진 쿼리는 빈 결과가 아니라 permission-denied로 거부된다. 위의 단일 문서
// 테스트들은 그 차이를 전혀 보지 못한다.
describe('deleteByOwner의 쿼리 모양', () => {
  /** 저장소 구현과 같은 모양: ownerId로 쿼리 → 받은 것을 배치로 삭제. */
  async function deleteByOwner(db, name, ownerId) {
    const found = await getDocs(
      query(collection(db, name), where('ownerId', '==', ownerId)),
    );
    const batch = writeBatch(db);
    found.docs.forEach((d) => batch.delete(d.ref));
    await batch.commit();
    return found.size;
  }

  test('자기 태스크는 쿼리해서 배치로 지울 수 있다', async () => {
    await seed('tasks/t1', task(ALICE));
    await seed('tasks/t2', task(ALICE));
    await seed('tasks/t3', task(BOB));

    const deleted = await assertSucceeds(
      deleteByOwner(verified(ALICE), 'tasks', ALICE),
    );

    assert.equal(deleted, 2, '남의 태스크까지 쿼리에 걸렸거나 덜 걸렸다');
    await assertSucceeds(getDoc(doc(verified(BOB), 'tasks/t3')));
  });

  test('자기 보드도 같은 모양으로 지울 수 있다', async () => {
    await seed('boards/b1', board(ALICE));
    await seed('boards/b2', board(BOB));

    const deleted = await assertSucceeds(
      deleteByOwner(verified(ALICE), 'boards', ALICE),
    );

    assert.equal(deleted, 1);
  });

  test('ownerId 필터가 없으면 쿼리 자체가 거부된다', async () => {
    // 전체 컬렉션을 쓸어 지우려는 구현이 들어오면 여기서 막힌다.
    await seed('tasks/t1', task(ALICE));
    await assertFails(getDocs(collection(verified(ALICE), 'tasks')));
    await assertFails(getDocs(collection(verified(ALICE), 'boards')));
  });

  test('남의 ownerId로는 쿼리하지 못한다', async () => {
    await seed('tasks/t1', task(BOB));
    await assertFails(
      getDocs(query(collection(verified(ALICE), 'tasks'),
        where('ownerId', '==', BOB))),
    );
  });

  test('미인증 사용자는 자기 것도 쿼리하지 못한다', async () => {
    await seed('tasks/t1', task(ALICE));
    await assertFails(
      getDocs(query(collection(unverified(ALICE), 'tasks'),
        where('ownerId', '==', ALICE))),
    );
  });
});

describe('규칙에 없는 컬렉션', () => {
  test('기본 거부다', async () => {
    await assertFails(
      setDoc(doc(verified(ALICE), 'anything/x'), { ownerId: ALICE }),
    );
  });
});

test('비로그인은 아무것도 못 한다', async () => {
  await seed('tasks/t1', task(ALICE));
  const anon = env.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(anon, 'tasks/t1')));
  await assertFails(setDoc(doc(anon, 'tasks/t2'), task(ALICE)));
});

describe('규칙 조회 제한 스파이크 — 쿼리 안의 get() 합산 여부', () => {
  test('기준선: 문서 1개짜리 그룹 쿼리는 통과한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('boards/gb1', groupBoard(GID));

    const db = verified(ALICE);
    const q = query(
      collection(db, 'boards'),
      where('groupId', '==', GID),
      where('minRole', 'in', ['viewer', 'editor']),
    );
    await assertSucceeds(getDocs(q));
  });

  test('판정: 문서 20개짜리 그룹 쿼리도 통과한다', async () => {
    // 합산되지 않으면 문서당 exists()+get() = 2회이므로 20개면 40회다.
    // 쿼리당 상한은 10회이므로 permission-denied가 된다.
    //
    // 이 테스트가 실패하면 스펙 7.4의 비정규화 설계를 버리고 폴백으로 간다 —
    // docs/superpowers/specs/2026-12-13-recurring-tasks-and-groups-design.md §11
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    for (let i = 0; i < 20; i++) {
      await seed(`boards/gb${i}`, groupBoard(GID));
    }

    const db = verified(ALICE);
    const q = query(
      collection(db, 'boards'),
      where('groupId', '==', GID),
      where('minRole', 'in', ['viewer', 'editor']),
    );
    const snap = await assertSucceeds(getDocs(q));
    assert.equal(snap.size, 20, '20개 전부 돌아와야 한다');
  });

  // 대조군. 원래 제안받은 모양은 `where('ownerId', 'in', [...])`뿐이었는데,
  // 그건 **minRole 필터가 없다**. 격리해보니 minRole 필터가 없으면 문서가
  // 몇 개든, 심지어 1개든 무조건 거부됐다 — 이유는 호출 예산이 아니라
  // 다른 메커니즘이다: Firestore는 list 쿼리를 "쿼리 필터만으로 모든 가능한
  // 문서에 대해 규칙이 안전한지" 구조적으로 증명하려 하고, minRole 필터가
  // 없으면 (minRole이 없거나 깨진 기형 문서가 섞여 들어올 수 있다는 가능성
  // 때문에) 그 증명이 실패해 쿼리 전체를 막는다 — 바로 아래
  // "권한 밖 보드가 섞이면..." 테스트, 그리고 규칙 파일 74-81행 주석이
  // 말하는 바로 그 메커니즘이다. 그래서 그 모양은 호출 예산과는 무관하게
  // 항상 거부였고, 예산을 재는 대조군으로 쓸 수 없었다.
  //
  // 그 확인 결과 바로 아래, 진짜 대조군. `groupId in [서로 다른 값들]` +
  // `minRole in [...]`로 바꿔 membershipPath(gid)가 문서마다 달라지게
  // 하면서도 그 구조적 증명은 통과하게 만든다. 이 모양으로 실측한 임계값은
  // **정확히 10개(성공)/11개(실패)**였다 — 추정했던 5~6개가 아니다.
  // 그 차이가 말해주는 것: 같은 문서 안에서 exists()+get()을 같은 경로에
  // 두 번 부르는 것도 **합산되지 않고 캐시된다**(실질 1회) — 그래서 서로
  // 다른 경로 하나당 1회씩 쌓이고, 정확히 10개에서 예산이 바닥난다.
  //
  // 즉 "합산되지 않는다"는 틀렸다: 서로 다른 경로는 분명히 쌓인다(대조군이
  // 거부됨으로써 입증). 다만 우리가 가정한 "문서당 2회"가 아니라 "문서당
  // (같은 경로 내에서는) 1회"였다 — 그래서 원 판정 테스트의 20개 동일
  // groupId 쿼리가 통과한 것은 **합산 자체가 없어서가 아니라, 모든 문서가
  // 가리키는 경로가 하나뿐이라 캐시가 그 하나의 경로에 대해서만 작동했기
  // 때문**이다. 설계가 기대한 바로 그 메커니즘이고, 대조군이 그것을
  // 입증한다.
  test('대조군: 서로 다른 그룹 10개는 통과한다 — 예산 경계 바로 안쪽', async () => {
    for (let i = 0; i < 10; i++) {
      await seed(`groups/c10_${i}/members/${ALICE}`, membership(ALICE, `c10_${i}`, 'editor'));
      await seed(`boards/cb10_${i}`, groupBoard(`c10_${i}`));
    }
    const db = verified(ALICE);
    const groupIds = Array.from({ length: 10 }, (_, i) => `c10_${i}`);
    const snap = await assertSucceeds(getDocs(query(
      collection(db, 'boards'),
      where('groupId', 'in', groupIds),
      where('minRole', 'in', ['viewer', 'editor']),
    )));
    assert.equal(snap.size, 10);
  });

  test('대조군: 서로 다른 그룹 11개는 거부된다 — 예산이 실제로 강제된다', async () => {
    // 10개(위)는 통과하고 11개(여기)는 거부된다. 문서 수가 하나 늘었을
    // 뿐인데 갈린다는 것 자체가, 에뮬레이터가 "제한이 아예 없는" 것이
    // 아니라 실제로 호출 수를 세고 있다는 증거다. 그리고 그 경계가
    // 정확히 10이라는 것은, 서로 다른 경로 각각이 1회씩 예산을 쓴다는
    // 뜻이다(경로당 exists()+get() 두 콜은 그 경로 안에서 캐시된다).
    for (let i = 0; i < 11; i++) {
      await seed(`groups/c11_${i}/members/${ALICE}`, membership(ALICE, `c11_${i}`, 'editor'));
      await seed(`boards/cb11_${i}`, groupBoard(`c11_${i}`));
    }
    const db = verified(ALICE);
    const groupIds = Array.from({ length: 11 }, (_, i) => `c11_${i}`);
    await assertFails(getDocs(query(
      collection(db, 'boards'),
      where('groupId', 'in', groupIds),
      where('minRole', 'in', ['viewer', 'editor']),
    )));
  });

  test('권한 밖 보드가 결과에 섞이면 쿼리 전체가 거부된다', async () => {
    // editor인 사람이 minRole:'admin' 보드까지 긁으려 하면, 그 한 건 때문에
    // 쿼리 전체가 막힌다. 클라이언트가 minRole 필터를 반드시 걸어야 하는
    // 이유이고, 그래서 minRole을 문서에 비정규화한다.
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'viewer' }));
    await seed('boards/gb2', groupBoard(GID, { minRole: 'admin' }));

    const db = verified(ALICE);
    await assertFails(getDocs(query(
      collection(db, 'boards'),
      where('groupId', '==', GID),
    )));
    // 필터를 제대로 걸면 통과한다.
    await assertSucceeds(getDocs(query(
      collection(db, 'boards'),
      where('groupId', '==', GID),
      where('minRole', 'in', ['viewer', 'editor']),
    )));
  });
});

describe('tasks — 반복 필드 (1.1.0)', () => {
  test('반복 규칙을 담아 만들 수 있다', async () => {
    await assertSucceeds(setDoc(doc(verified(ALICE), 'tasks/t1'), task(ALICE, {
      recurrence: { type: 'weekly', weekdays: [1, 3, 5] },
    })));
  });

  test('반복 규칙이 없어도 만들 수 있다 — 필수가 아니다', async () => {
    // 이것이 깨지면 1.0.0이 태스크를 못 만든다.
    await assertSucceeds(setDoc(doc(verified(ALICE), 'tasks/t2'), task(ALICE)));
  });

  test('반복 없는 기존 문서의 수정이 막히지 않는다', async () => {
    // firestore.rules의 경고: "필수 필드를 늘리면 그 필드가 없는 기존
    // 문서의 수정이 조용히 막힌다." 1.0.0이 만든 문서가 바로 그것이다.
    await seed('tasks/t3', task(ALICE));
    await assertSucceeds(
      updateDoc(doc(verified(ALICE), 'tasks/t3'), { title: 'renamed' }),
    );
  });

  test('weekdays가 7개를 넘으면 거부된다 — 비용 남용 차단', async () => {
    await assertFails(setDoc(doc(verified(ALICE), 'tasks/t4'), task(ALICE, {
      recurrence: { type: 'weekly', weekdays: Array(100).fill(1) },
    })));
  });

  test('weekdays 정확히 7개는 허용된다 — 경계', async () => {
    await assertSucceeds(setDoc(doc(verified(ALICE), 'tasks/t5'), task(ALICE, {
      recurrence: { type: 'weekly', weekdays: Array(7).fill(1) },
    })));
  });

  test('weekdays 정확히 8개는 거부된다 — 경계에서 하나 넘음', async () => {
    await assertFails(setDoc(doc(verified(ALICE), 'tasks/t6'), task(ALICE, {
      recurrence: { type: 'weekly', weekdays: Array(8).fill(1) },
    })));
  });

  test('recurrence: null도 허용된다 — toFirestore()가 흔히 쓰는 모양', async () => {
    // 'recurrence' in d는 값이 null이어도 키가 있으면 true다(존재 검사라
    // 값을 안 본다). 그래서 boundedRecurrence의 첫 절(!('recurrence' in d))은
    // 여기서 false가 되고, 두 번째 절(d.recurrence == null)이 통과시킨다.
    await assertSucceeds(setDoc(doc(verified(ALICE), 'tasks/t7'), task(ALICE, {
      recurrence: null,
    })));
  });

  test('title만 보내는 update는 기존 weekdays 7개가 병합된 채로도 통과한다', async () => {
    // update의 request.resource.data는 병합된 결과다 — 클라이언트가
    // title만 보내도, 검사 시점엔 기존 recurrence.weekdays(7개)가 함께
    // 들어 있다. 그 병합 문서가 상한 이내라 통과해야 한다.
    await seed('tasks/t8', task(ALICE, {
      recurrence: { type: 'weekly', weekdays: Array(7).fill(1) },
    }));
    await assertSucceeds(
      updateDoc(doc(verified(ALICE), 'tasks/t8'), { title: 'renamed' }),
    );
  });
});

const history = (ownerId, over = {}) => ({
  ownerId,
  seriesId: 's1',
  boardId: 'b1',
  title: '쓰레기 버리기',
  occurrenceDate: new Date('2026-12-07'),
  done: false,
  recordedAt: new Date(),
  ...over,
});

describe('taskHistory — 소유권', () => {
  test('소유자는 자기 기록을 읽는다', async () => {
    await seed('taskHistory/s1_20261207', history(ALICE));
    await assertSucceeds(getDoc(doc(verified(ALICE), 'taskHistory/s1_20261207')));
  });

  test('남의 기록은 읽지 못한다', async () => {
    await seed('taskHistory/s1_20261207', history(ALICE));
    await assertFails(getDoc(doc(verified(BOB), 'taskHistory/s1_20261207')));
  });

  test('자기 uid로 쓰는 것은 된다', async () => {
    await assertSucceeds(
      setDoc(doc(verified(ALICE), 'taskHistory/s1_20261207'), history(ALICE)),
    );
  });

  test('남의 uid로 쓰는 것은 안 된다', async () => {
    await assertFails(
      setDoc(doc(verified(BOB), 'taskHistory/s1_20261207'), history(ALICE)),
    );
  });

  test('같은 문서를 다시 쓰는 것은 된다 — 전진 패스가 멱등이려면 필요하다', async () => {
    await seed('taskHistory/s1_20261207', history(ALICE));
    await assertSucceeds(
      setDoc(doc(verified(ALICE), 'taskHistory/s1_20261207'),
             history(ALICE, { done: true })),
    );
  });

  test('소유권을 남에게 넘기는 수정은 거부된다', async () => {
    await seed('taskHistory/s1_20261207', history(ALICE));
    await assertFails(
      updateDoc(doc(verified(ALICE), 'taskHistory/s1_20261207'), { ownerId: BOB }),
    );
  });

  test('이메일 미인증 계정은 쓰지 못한다', async () => {
    await assertFails(
      setDoc(doc(unverified(ALICE), 'taskHistory/s1_20261207'), history(ALICE)),
    );
  });

  test('제목이 200자를 넘으면 거부된다', async () => {
    await assertFails(
      setDoc(doc(verified(ALICE), 'taskHistory/s1_20261207'),
             history(ALICE, { title: 'x'.repeat(201) })),
    );
  });
});

// Plan 03 Task 3 — 그룹 문서, 멤버십 쓰기, collectionGroup 읽기.
//
// 초대 코드(inviteCodes) 자체의 규칙은 아직 없다(Task 4). 그래도
// inviteGrants/inviteValid는 이미 멤버 create 규칙이 쓰므로, 유효한 초대를
// 가정하는 테스트는 `seed()`로 inviteCodes 문서를 규칙 우회해 심는다 —
// 위 스파이크 describe가 멤버·보드 문서를 심을 때와 같은 방법이다.
const groupDoc = (ownerId, over = {}) => ({
  ownerId,
  name: 'a group',
  createdAt: new Date(),
  ...over,
});

const inviteCode = (gid, role, over = {}) => ({
  groupId: gid,
  role,
  createdBy: ALICE,
  expiresAt: new Date(Date.now() + 7 * 24 * 60 * 60 * 1000),
  maxUses: 1,
  useCount: 0,
  revoked: false,
  ...over,
});

describe('groups/{gid}', () => {
  test('비멤버는 그룹 문서를 읽지 못한다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await assertFails(getDoc(doc(verified(BOB), `groups/${GID}`)));
  });

  test('멤버는 그룹 문서를 읽는다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'editor'));
    await assertSucceeds(getDoc(doc(verified(BOB), `groups/${GID}`)));
  });

  test('admin이 아닌 멤버는 그룹 이름을 바꾸지 못한다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'editor'));
    await assertFails(
      updateDoc(doc(verified(BOB), `groups/${GID}`), { name: 'renamed' }),
    );
  });

  test('admin 멤버는 그룹 이름을 바꾼다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'admin'));
    await assertSucceeds(
      updateDoc(doc(verified(BOB), `groups/${GID}`), { name: 'renamed' }),
    );
  });

  test('ownerId를 남에게 넘기는 update는 거부된다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await assertFails(
      updateDoc(doc(verified(ALICE), `groups/${GID}`), { ownerId: BOB }),
    );
  });

  test('관리자도 그룹을 삭제하지 못한다 — 소유자만 가능하다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'admin'));
    await assertFails(deleteDoc(doc(verified(BOB), `groups/${GID}`)));
  });

  test('소유자는 그룹을 삭제한다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await assertSucceeds(deleteDoc(doc(verified(ALICE), `groups/${GID}`)));
  });
});

describe('groups/{gid}/members/{uid} — 가입(create)', () => {
  test('남의 멤버 문서를 만들지 못한다 — uid 불일치', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed('inviteCodes/CODE1', inviteCode(GID, 'editor'));
    await assertFails(
      setDoc(doc(verified(BOB), `groups/${GID}/members/${ALICE}`), {
        ...membership(ALICE, GID, 'editor'),
        code: 'CODE1',
      }),
    );
  });

  // 코드 없이는 못 만든다 — **보통의 가입 경로** 얘기다. 그룹 소유자
  // 본인의 admin 자기 부트스트랩은 **예외**로, 코드 없이 성공해야
  // 한다(아래 "소유자 자기 부트스트랩" describe 참고 — 그 경로가 없으면
  // 그룹을 만든 사람조차 자기 그룹을 관리하지 못한다는 버그였다). 그래서
  // 여기서는 비소유자(BOB)로 일반 가입을 시도해 그 경로가 여전히
  // 코드를 요구하는지만 본다.
  test('코드 없이 멤버 문서를 만들지 못한다 — 보통의 가입 경로(비소유자)', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await assertFails(
      setDoc(doc(verified(BOB), `groups/${GID}/members/${BOB}`),
             membership(BOB, GID, 'viewer')),
    );
  });

  test('만료된 코드로는 가입하지 못한다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed('inviteCodes/EXPIRED1', inviteCode(GID, 'editor', {
      expiresAt: new Date(Date.now() - 1000),
    }));
    await assertFails(
      setDoc(doc(verified(BOB), `groups/${GID}/members/${BOB}`), {
        ...membership(BOB, GID, 'editor'),
        code: 'EXPIRED1',
      }),
    );
  });

  test('maxUses를 채운 코드로는 가입하지 못한다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed('inviteCodes/USED1', inviteCode(GID, 'editor', {
      maxUses: 1,
      useCount: 1,
    }));
    await assertFails(
      setDoc(doc(verified(BOB), `groups/${GID}/members/${BOB}`), {
        ...membership(BOB, GID, 'editor'),
        code: 'USED1',
      }),
    );
  });

  test('폐기된(revoked) 코드로는 가입하지 못한다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed('inviteCodes/REVOKED1', inviteCode(GID, 'editor', {
      revoked: true,
    }));
    await assertFails(
      setDoc(doc(verified(BOB), `groups/${GID}/members/${BOB}`), {
        ...membership(BOB, GID, 'editor'),
        code: 'REVOKED1',
      }),
    );
  });

  test('초대장의 역할과 다른 역할로는 가입하지 못한다 — editor 초대장으로 admin 시도', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed('inviteCodes/EDITOR1', inviteCode(GID, 'editor'));
    await assertFails(
      setDoc(doc(verified(BOB), `groups/${GID}/members/${BOB}`), {
        ...membership(BOB, GID, 'admin'),
        code: 'EDITOR1',
      }),
    );
  });

  test('초대장과 일치하는 역할로는 가입한다 — 단, 사용 횟수를 함께 올려야 한다', async () => {
    // 한때 이 테스트는 맨 setDoc 하나로 통과했다. 그게 구멍이었다 —
    // 규칙이 `useCount` 증가를 요구하지 않으니 1회용 코드로 무제한 가입이
    // 됐다. 앱은 트랜잭션으로 둘을 묶으므로 정상 경로는 그대로다.
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed('inviteCodes/EDITOR2', inviteCode(GID, 'editor'));

    const db = verified(BOB);
    await assertSucceeds(runTransaction(db, async (tx) => {
      const inviteRef = doc(db, 'inviteCodes/EDITOR2');
      const snap = await tx.get(inviteRef);
      tx.set(doc(db, `groups/${GID}/members/${BOB}`), {
        ...membership(BOB, GID, 'editor'),
        code: 'EDITOR2',
      });
      tx.update(inviteRef, { useCount: snap.data().useCount + 1 });
    }));
  });

  test('사용 횟수를 올리지 않는 맨 가입 쓰기는 거부된다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed('inviteCodes/EDITOR3', inviteCode(GID, 'editor'));
    await assertFails(
      setDoc(doc(verified(BOB), `groups/${GID}/members/${BOB}`), {
        ...membership(BOB, GID, 'editor'),
        code: 'EDITOR3',
      }),
    );
  });
});

describe('groups/{gid}/members/{uid} — 역할 변경(update)·탈퇴·추방(delete)', () => {
  test('관리자는 남의 역할을 바꾼다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'viewer'));
    await assertSucceeds(
      updateDoc(doc(verified(ALICE), `groups/${GID}/members/${BOB}`),
                { role: 'editor' }),
    );
  });

  test('관리자도 자기 역할은 못 바꾼다 — 마지막 관리자의 자기 강등을 막는다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await assertFails(
      updateDoc(doc(verified(ALICE), `groups/${GID}/members/${ALICE}`),
                { role: 'viewer' }),
    );
  });

  test('admin이 아닌 멤버는 남의 역할을 바꾸지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'viewer'));
    await assertFails(
      updateDoc(doc(verified(ALICE), `groups/${GID}/members/${BOB}`),
                { role: 'editor' }),
    );
  });

  test('본인은 탈퇴할 수 있다 — 소유자가 아니면', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'viewer'));
    await assertSucceeds(
      deleteDoc(doc(verified(BOB), `groups/${GID}/members/${BOB}`)),
    );
  });

  test('관리자는 비소유자 멤버를 추방한다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'viewer'));
    await assertSucceeds(
      deleteDoc(doc(verified(ALICE), `groups/${GID}/members/${BOB}`)),
    );
  });

  test('소유자의 멤버 문서는 본인도 삭제하지 못한다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await assertFails(
      deleteDoc(doc(verified(ALICE), `groups/${GID}/members/${ALICE}`)),
    );
  });

  test('소유자의 멤버 문서는 다른 관리자도 삭제하지 못한다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'admin'));
    await assertFails(
      deleteDoc(doc(verified(BOB), `groups/${GID}/members/${ALICE}`)),
    );
  });
});

describe('members collectionGroup — "내 그룹 목록"', () => {
  test('내 uid로 거르는 쿼리는 통과한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    const db = verified(ALICE);
    const q = query(collectionGroup(db, 'members'), where('uid', '==', ALICE));
    const snap = await assertSucceeds(getDocs(q));
    assert.equal(snap.size, 1);
  });

  test('남의 uid로 거르는 쿼리는 거부된다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    const db = verified(BOB);
    const q = query(collectionGroup(db, 'members'), where('uid', '==', ALICE));
    await assertFails(getDocs(q));
  });
});

// 기존 59개 테스트의 어떤 줄도 고치지 않았다는 것은 테스트가 아니라 git
// diff로 확인한다 — `git diff 027e2a8 HEAD -- firestore_rules_test/rules.test.mjs
// | grep '^-' | grep -v '^---'`가 비어야 한다. 보고서에 그 명령의 출력을
// 그대로 싣는다.

// 조회 제한 재확인: 멤버 20명짜리 그룹의 멤버 목록 쿼리.
//
// 위 "규칙 조회 제한 스파이크"는 **보드** 쿼리(where('groupId',...))에서
// 경로 하나로 묶이는 것을 쟀다. 여기서는 **멤버 목록 자체**를 읽는
// 쿼리다 — 읽기 규칙이 `request.auth.uid == uid || hasRole(gid,'admin')`
// 이므로, admin으로 읽으면 20개 문서 전부가 hasRole 쪽으로 평가되고
// hasRole이 보는 경로는 요청자 자신의 membershipPath(gid) **하나뿐**이다.
// 이 쿼리 모양에서도 스파이크의 전제가 성립하는지가 핵심이다.
describe('groups/{gid}/members — 조회 제한(멤버 20명)', () => {
  test('멤버 20명짜리 그룹의 멤버 목록 쿼리가 통과한다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    for (let i = 0; i < 19; i++) {
      await seed(`groups/${GID}/members/member${i}`,
                 membership(`member${i}`, GID, 'viewer'));
    }

    const db = verified(ALICE);
    const snap = await assertSucceeds(
      getDocs(collection(db, `groups/${GID}/members`)),
    );
    assert.equal(snap.size, 20, '20개 전부 돌아와야 한다');
  });
});

// 그룹 생성 — 소유자 자기 부트스트랩(getAfter).
//
// Task 3 커밋 직후 발견된 버그: 멤버 create 규칙이 inviteGrants를 무조건
// 요구해서, 그룹을 막 만든 소유자조차 자기 admin 멤버 문서를 못 만들었다
// — 위 describe의 "코드 없이 멤버 문서를 만들지 못한다" 테스트가 원래
// (고치기 전) ALICE 자신으로 이 시나리오를 돌려 그 거부를 보여 줬었다.
// 지금은 그 테스트를 비소유자(BOB)의 보통 가입 경로로 바꿨다 — 소유자의
// 자기 부트스트랩은 더 이상 거부되지 않아야 하기 때문이다. 고친 규칙은
// `isGroupOwnerAfter`로 **배치 이후** 상태를 보고 소유자의 자기 admin
// 부트스트랩만 예외로 연다. 여기서는 그 고침 자체를 — 그리고 `getAfter`가
// 실제로 그 역할을 하고 있다는 것을 — 검증한다.
describe('groups/{gid}/members/{uid} — 소유자 자기 부트스트랩', () => {
  // GroupRepositoryFirebase.create()가 실제로 쓰는 모양: 그룹 문서와
  // 소유자의 admin 멤버 문서를 **한 WriteBatch**에 담아 커밋한다. 그룹을
  // 먼저 seed()로 심어 두고 나중에 멤버만 만드는 테스트는 이 순서를
  // 재현하지 못한다 — 그때는 멤버 쓰기를 평가하는 시점에 그룹 문서가
  // 이미 있어서, get()/exists() 기반이었어도 통과해버린다.
  const bootstrapBatch = (db, gid, uid) => {
    const batch = writeBatch(db);
    batch.set(doc(db, `groups/${gid}`), groupDoc(uid));
    batch.set(doc(db, `groups/${gid}/members/${uid}`), membership(uid, gid, 'admin'));
    return batch.commit();
  };

  test('실제 배치 경로: 그룹 문서 + 소유자 admin 멤버를 한 WriteBatch로 함께 쓰면 성공한다', async () => {
    const db = verified(ALICE);
    await assertSucceeds(bootstrapBatch(db, 'bootstrap-real', ALICE));

    const groupSnap = await getDoc(doc(db, 'groups/bootstrap-real'));
    const memberSnap = await getDoc(doc(db, `groups/bootstrap-real/members/${ALICE}`));
    assert.equal(groupSnap.exists(), true);
    assert.equal(memberSnap.exists(), true);
    assert.equal(memberSnap.data().role, 'admin');
  });

  // 트랩이 진짜였다는 증거. isGroupOwnerAfter를 get()/exists()(배치
  // **이전** 상태)로 바꾼 규칙을 별도의 임시 환경에 올려, 위와 **똑같은**
  // 배치가 이번에는 거부되는지 본다. 파일은 건드리지 않는다 — 메모리에서
  // 문자열만 바꾼 두 번째 테스트 환경을 쓰고 끝나면 지운다.
  test('대조군: get()/exists() 기반이었다면 같은 배치가 거부됐을 것이다', async () => {
    const realRules = readFileSync('../firestore.rules', 'utf8');
    const getBasedRules = realRules
      .replace('existsAfter(', 'exists(')
      .replace('getAfter(', 'get(');
    // 바꿔치기가 실제로 일어났다는 것부터 확인한다 — 안 그러면 이 테스트는
    // "거부됨"을 증명하는 게 아니라 원본 규칙을 그대로 돈 것일 수 있다.
    assert.notEqual(getBasedRules, realRules);
    assert.ok(getBasedRules.includes('function isGroupOwnerAfter(gid, uid) {\n      return exists('));

    const trapEnv = await initializeTestEnvironment({
      projectId: 'kanban-rules-test-trap',
      firestore: { rules: getBasedRules },
    });
    try {
      const db = trapEnv.authenticatedContext(ALICE, { email_verified: true }).firestore();
      await assertFails(bootstrapBatch(db, 'bootstrap-trap', ALICE));
    } finally {
      await trapEnv.cleanup();
    }
  });

  test('비소유자는 자기 admin 멤버 문서를 코드 없이 만들지 못한다', async () => {
    // 그룹은 ALICE 소유다 — BOB은 부트스트랩 경로를 탈 수 없다.
    await seed('groups/g-bootstrap-abuse1', groupDoc(ALICE));
    await assertFails(
      setDoc(doc(verified(BOB), 'groups/g-bootstrap-abuse1/members/' + BOB),
             membership(BOB, 'g-bootstrap-abuse1', 'admin')),
    );
  });

  test('소유자도 부트스트랩 경로로 admin이 아닌 역할은 못 받는다 — editor면 코드가 필요하다', async () => {
    await seed('groups/g-bootstrap-abuse2', groupDoc(ALICE));
    await assertFails(
      setDoc(doc(verified(ALICE), 'groups/g-bootstrap-abuse2/members/' + ALICE),
             membership(ALICE, 'g-bootstrap-abuse2', 'editor')),
    );
  });

  test('소유자도 남의 멤버 문서는 부트스트랩 경로로 만들지 못한다 — uid 불일치', async () => {
    await seed('groups/g-bootstrap-abuse3', groupDoc(ALICE));
    await assertFails(
      setDoc(doc(verified(ALICE), 'groups/g-bootstrap-abuse3/members/' + BOB),
             { ...membership(BOB, 'g-bootstrap-abuse3', 'admin') }),
    );
  });

  test('그룹의 실제 ownerId와 다른 사람은 부트스트랩 경로를 타지 못한다', async () => {
    // ownerId는 ALICE인데, BOB이 "내가 소유자다"라는 뜻으로 자기 admin
    // 멤버 문서를 만들려 한다 — isGroupOwnerAfter(gid, BOB)이 false라서
    // (실제 ownerId가 ALICE이므로) 거부돼야 한다.
    await seed('groups/g-bootstrap-abuse4', groupDoc(ALICE));
    await assertFails(
      setDoc(doc(verified(BOB), 'groups/g-bootstrap-abuse4/members/' + BOB),
             membership(BOB, 'g-bootstrap-abuse4', 'admin')),
    );
  });
});

// Plan 03 Task 4 — inviteCodes 자체의 규칙(단건 조회만 열고 쿼리는
// 전면 금지, 관리자만 만들고 지운다, update는 '폐기' 아니면 '사용 횟수
// +1' 둘 중 하나로만 좁힌다).
describe('inviteCodes/{code} — 조회(get/list)', () => {
  test('단건 조회(get)는 인증된 사용자에게 열려 있다', async () => {
    await seed('inviteCodes/CODE-GET', inviteCode(GID, 'editor'));
    await assertSucceeds(getDoc(doc(verified(BOB), 'inviteCodes/CODE-GET')));
  });

  // 코드 자체가 비밀이다 — 쿼리를 열면 전수 열거가 된다.
  test('list 쿼리는 거부된다', async () => {
    await seed('inviteCodes/CODE-LIST', inviteCode(GID, 'editor'));
    await assertFails(getDocs(collection(verified(ALICE), 'inviteCodes')));
  });
});

describe('inviteCodes/{code} — 생성(create)', () => {
  test('그룹 관리자는 editor·viewer 초대 코드를 만든다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await assertSucceeds(
      setDoc(doc(verified(ALICE), 'inviteCodes/MK-EDITOR1'),
             inviteCode(GID, 'editor', { createdBy: ALICE })),
    );
    await assertSucceeds(
      setDoc(doc(verified(ALICE), 'inviteCodes/MK-VIEWER1'),
             inviteCode(GID, 'viewer', { createdBy: ALICE })),
    );
  });

  test('관리자가 아니면 초대 코드를 만들지 못한다', async () => {
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'editor'));
    await assertFails(
      setDoc(doc(verified(BOB), 'inviteCodes/MK-NOADMIN'),
             inviteCode(GID, 'editor', { createdBy: BOB })),
    );
  });

  // 초대로 admin을 줄 수 없다는 계약 — role 자체가 그 값을 거부한다.
  test('role이 admin인 초대 코드는 만들지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await assertFails(
      setDoc(doc(verified(ALICE), 'inviteCodes/MK-ADMIN'),
             inviteCode(GID, 'admin', { createdBy: ALICE })),
    );
  });

  test('createdBy가 자기 자신이 아니면 거부된다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await assertFails(
      setDoc(doc(verified(ALICE), 'inviteCodes/MK-IMPERSONATE'),
             inviteCode(GID, 'editor', { createdBy: BOB })),
    );
  });

  test('useCount가 0이 아닌 채로는 만들지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await assertFails(
      setDoc(doc(verified(ALICE), 'inviteCodes/MK-NONZERO'),
             inviteCode(GID, 'editor', { createdBy: ALICE, useCount: 1 })),
    );
  });

  test('revoked가 true인 채로는 만들지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await assertFails(
      setDoc(doc(verified(ALICE), 'inviteCodes/MK-REVOKEDTRUE'),
             inviteCode(GID, 'editor', { createdBy: ALICE, revoked: true })),
    );
  });

  test('maxUses가 0 이하이거나 100을 넘으면 만들지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await assertFails(
      setDoc(doc(verified(ALICE), 'inviteCodes/MK-ZERO'),
             inviteCode(GID, 'editor', { createdBy: ALICE, maxUses: 0 })),
    );
    await assertFails(
      setDoc(doc(verified(ALICE), 'inviteCodes/MK-OVER100'),
             inviteCode(GID, 'editor', { createdBy: ALICE, maxUses: 101 })),
    );
  });
});

// 필수 검증 3·4 — update 규칙의 두 갈래(관리자의 폐기, 가입자의 +1)가
// 서로의 필드를 침범하지 못한다. hasOnly가 지키는 것이 바로 이 경계다.
describe('inviteCodes/{code} — 변경(update)의 두 갈래', () => {
  test('가입자는 useCount만 1 올릴 수 있다', async () => {
    await seed('inviteCodes/UP-OK', inviteCode(GID, 'editor', {
      useCount: 0, maxUses: 5,
    }));
    await assertSucceeds(
      updateDoc(doc(verified(BOB), 'inviteCodes/UP-OK'), { useCount: 1 }),
    );
  });

  // 필수 검증 3: useCount와 함께 role을 고치려는 쓰기는 거부된다 — 이것이
  // hasOnly(['useCount'])가 막는 권한 상승 경로다.
  test('useCount와 role을 동시에 고치면 거부된다 — 권한 상승 경로', async () => {
    await seed('inviteCodes/UP-ESCALATE', inviteCode(GID, 'editor', {
      useCount: 0, maxUses: 5,
    }));
    await assertFails(
      updateDoc(doc(verified(BOB), 'inviteCodes/UP-ESCALATE'),
                { useCount: 1, role: 'admin' }),
    );
  });

  test('useCount를 1 넘게 건너뛰면 거부된다', async () => {
    await seed('inviteCodes/UP-SKIP', inviteCode(GID, 'editor', {
      useCount: 0, maxUses: 5,
    }));
    await assertFails(
      updateDoc(doc(verified(BOB), 'inviteCodes/UP-SKIP'), { useCount: 2 }),
    );
  });

  test('maxUses에 이미 도달한 코드는 useCount를 더 올릴 수 없다', async () => {
    await seed('inviteCodes/UP-MAXED', inviteCode(GID, 'editor', {
      useCount: 1, maxUses: 1,
    }));
    await assertFails(
      updateDoc(doc(verified(BOB), 'inviteCodes/UP-MAXED'), { useCount: 2 }),
    );
  });

  test('폐기된 코드는 useCount를 올릴 수 없다', async () => {
    await seed('inviteCodes/UP-REVOKED', inviteCode(GID, 'editor', {
      useCount: 0, maxUses: 5, revoked: true,
    }));
    await assertFails(
      updateDoc(doc(verified(BOB), 'inviteCodes/UP-REVOKED'), { useCount: 1 }),
    );
  });

  test('만료된 코드는 useCount를 올릴 수 없다', async () => {
    await seed('inviteCodes/UP-EXPIRED', inviteCode(GID, 'editor', {
      useCount: 0, maxUses: 5, expiresAt: new Date(Date.now() - 1000),
    }));
    await assertFails(
      updateDoc(doc(verified(BOB), 'inviteCodes/UP-EXPIRED'), { useCount: 1 }),
    );
  });

  test('관리자는 revoked만 바꿀 수 있다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed('inviteCodes/UP-ADMIN-REVOKE', inviteCode(GID, 'editor'));
    await assertSucceeds(
      updateDoc(doc(verified(ALICE), 'inviteCodes/UP-ADMIN-REVOKE'),
                { revoked: true }),
    );
  });

  // 필수 검증 4 전반부: 관리자도 revoked와 함께 role을 고치면 거부된다.
  test('관리자도 revoked와 함께 role을 고치면 거부된다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed('inviteCodes/UP-ADMIN-ROLE', inviteCode(GID, 'editor'));
    await assertFails(
      updateDoc(doc(verified(ALICE), 'inviteCodes/UP-ADMIN-ROLE'),
                { revoked: true, role: 'viewer' }),
    );
  });

  // 필수 검증 4 후반부: 관리자도 maxUses는 못 바꾼다.
  test('관리자도 maxUses는 못 바꾼다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed('inviteCodes/UP-ADMIN-MAXUSES', inviteCode(GID, 'editor'));
    await assertFails(
      updateDoc(doc(verified(ALICE), 'inviteCodes/UP-ADMIN-MAXUSES'),
                { maxUses: 10 }),
    );
  });

  test('관리자가 아닌 멤버는 revoked도 바꾸지 못한다', async () => {
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'editor'));
    await seed('inviteCodes/UP-NONADMIN-REVOKE', inviteCode(GID, 'editor'));
    await assertFails(
      updateDoc(doc(verified(BOB), 'inviteCodes/UP-NONADMIN-REVOKE'),
                { revoked: true }),
    );
  });
});

describe('inviteCodes/{code} — 삭제(delete)', () => {
  test('관리자가 코드를 삭제한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed('inviteCodes/DEL-OK', inviteCode(GID, 'editor'));
    await assertSucceeds(deleteDoc(doc(verified(ALICE), 'inviteCodes/DEL-OK')));
  });

  test('관리자가 아니면 코드를 삭제하지 못한다', async () => {
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'editor'));
    await seed('inviteCodes/DEL-NOADMIN', inviteCode(GID, 'editor'));
    await assertFails(deleteDoc(doc(verified(BOB), 'inviteCodes/DEL-NOADMIN')));
  });
});

// 가입 트랜잭션 — InviteRepositoryFirebase.join()과 같은 모양(코드 재확인
// → 멤버 문서 생성 → useCount 증가)을 실제 규칙·실제 Firestore 트랜잭션
// 위에서 재현한다. Dart 쪽 로직을 신뢰하지 않고 그 로직이 의존하는 서버
// 조건(규칙 + 트랜잭션 직렬화)을 직접 쏴서 본다.
const joinViaCode = (db, code, uid) =>
  runTransaction(db, async (tx) => {
    const inviteRef = doc(db, 'inviteCodes', code);
    const inviteSnap = await tx.get(inviteRef);
    if (!inviteSnap.exists()) throw new Error('invite-not-found');
    const invite = inviteSnap.data();

    const memberRef = doc(db, `groups/${invite.groupId}/members/${uid}`);
    const memberSnap = await tx.get(memberRef);
    if (memberSnap.exists()) return invite.groupId;

    const now = new Date();
    if (invite.revoked
        || invite.useCount >= invite.maxUses
        || invite.expiresAt.toDate() <= now) {
      throw new Error('invite-invalid');
    }

    tx.set(memberRef, {
      uid, groupId: invite.groupId, role: invite.role, joinedAt: now, code,
    });
    tx.update(inviteRef, { useCount: invite.useCount + 1 });
    return invite.groupId;
  });

describe('가입 트랜잭션 — join()', () => {
  // 필수 검증 1
  test('유효한 코드로 가입하면 멤버 문서가 생기고 useCount가 1 오른다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed('inviteCodes/JOIN-OK', inviteCode(GID, 'editor', { maxUses: 5 }));

    const groupId = await joinViaCode(verified(BOB), 'JOIN-OK', BOB);
    assert.equal(groupId, GID);

    const memberSnap = await getDoc(doc(verified(BOB), `groups/${GID}/members/${BOB}`));
    assert.equal(memberSnap.exists(), true);
    assert.equal(memberSnap.data().role, 'editor');

    const inviteSnap = await getDoc(doc(verified(BOB), 'inviteCodes/JOIN-OK'));
    assert.equal(inviteSnap.data().useCount, 1);
  });

  // 필수 검증 2
  test('만료·초과·revoked 코드로는 멤버 문서가 생기지 않는다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed('inviteCodes/JOIN-EXPIRED', inviteCode(GID, 'editor', {
      expiresAt: new Date(Date.now() - 1000),
    }));
    await seed('inviteCodes/JOIN-MAXED', inviteCode(GID, 'editor', {
      maxUses: 1, useCount: 1,
    }));
    await seed('inviteCodes/JOIN-REVOKED', inviteCode(GID, 'editor', {
      revoked: true,
    }));

    await assert.rejects(joinViaCode(verified(BOB), 'JOIN-EXPIRED', BOB));
    await assert.rejects(joinViaCode(verified(BOB), 'JOIN-MAXED', BOB));
    await assert.rejects(joinViaCode(verified(BOB), 'JOIN-REVOKED', BOB));

    // 자기 문서는 admin이 아니어도 읽을 수 있다(읽기 규칙의
    // `request.auth.uid == uid` 쪽) — ALICE는 이 그룹의 admin 멤버
    // 문서를 갖고 있지 않으므로(그룹 문서만 seed했다) BOB 자신으로 읽는다.
    for (const code of ['JOIN-EXPIRED', 'JOIN-MAXED', 'JOIN-REVOKED']) {
      const memberSnap = await getDoc(doc(verified(BOB), `groups/${GID}/members/${BOB}`));
      assert.equal(memberSnap.exists(), false, `${code}로 멤버 문서가 생기면 안 된다`);
    }
  });

  // 필수 검증 5 — 이미 멤버인 사람의 재사용.
  test('이미 멤버인 사람이 같은 코드를 또 쓰면 성공하고 useCount는 그대로다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed('inviteCodes/JOIN-REUSE', inviteCode(GID, 'editor', { maxUses: 5 }));

    await joinViaCode(verified(BOB), 'JOIN-REUSE', BOB);
    const secondGroupId = await joinViaCode(verified(BOB), 'JOIN-REUSE', BOB);
    assert.equal(secondGroupId, GID);

    const inviteSnap = await getDoc(doc(verified(ALICE), 'inviteCodes/JOIN-REUSE'));
    assert.equal(inviteSnap.data().useCount, 1, '재사용은 useCount를 올리지 않는다');
  });

  // 필수 검증 6 — 경쟁: maxUses:1인 코드로 두 사람이 동시에 가입한다.
  // 트랜잭션이 실제로 직렬화하는지를 **관찰**하고, 관찰한 그대로
  // 보고한다(주장하지 않는다).
  test('maxUses:1인 코드로 두 사람이 동시에 가입하면 한 명만 성공한다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed('inviteCodes/JOIN-RACE', inviteCode(GID, 'editor', { maxUses: 1 }));

    const results = await Promise.allSettled([
      joinViaCode(verified(BOB), 'JOIN-RACE', BOB),
      joinViaCode(verified('carol-uid'), 'JOIN-RACE', 'carol-uid'),
    ]);

    const fulfilled = results.filter((r) => r.status === 'fulfilled');
    const rejected = results.filter((r) => r.status === 'rejected');
    assert.equal(fulfilled.length, 1, `정확히 한 명만 성공해야 한다 — 실제: ${JSON.stringify(results)}`);
    assert.equal(rejected.length, 1);

    const inviteSnap = await getDoc(doc(verified(ALICE), 'inviteCodes/JOIN-RACE'));
    assert.equal(inviteSnap.data().useCount, 1, 'useCount가 정확히 1이어야 한다 — 2면 직렬화가 깨진 것');

    // 각자 자기 문서만 읽는다 — ALICE는 이 그룹의 admin 멤버 문서가 없다
    // (그룹 문서만 seed했다).
    const bobMember = await getDoc(doc(verified(BOB), `groups/${GID}/members/${BOB}`));
    const carolMember = await getDoc(doc(verified('carol-uid'), `groups/${GID}/members/carol-uid`));
    const memberCount = [bobMember, carolMember].filter((s) => s.exists()).length;
    assert.equal(memberCount, 1, '멤버 문서도 정확히 하나만 생겨야 한다');
  });
});

// Plan 03 Task 6 — 그룹 보드·태스크·히스토리 규칙.
//
// groupBoard·membership은 파일 위쪽(스파이크 섹션)에서 이미 쓰고 있는
// 헬퍼라 그대로 재사용한다. 태스크·히스토리용 헬퍼만 여기서 더한다.

/** 그룹 태스크. groupBoard와 같은 모양 — ownerId가 "group:<gid>"고
 *  groupId·minRole을 가진다. boardId는 groupBoard의 기본 id(gb1)를 가리킨다
 *  — 생성 규칙이 get(boards/{boardId})로 minRole을 대조하기 때문이다. */
const groupTask = (gid, over = {}) => ({
  ownerId: `group:${gid}`,
  groupId: gid,
  minRole: 'viewer',
  title: 'a group task',
  description: '',
  status: 'backlog',
  boardId: 'gb1',
  createdAt: new Date(),
  ...over,
});

/** 그룹 히스토리. tasks와 같은 이유로 같은 모양이다. */
const groupHistory = (gid, over = {}) => ({
  ownerId: `group:${gid}`,
  groupId: gid,
  minRole: 'viewer',
  seriesId: 's1',
  boardId: 'gb1',
  title: 'a group history',
  occurrenceDate: new Date(),
  done: false,
  ...over,
});

describe('boards — 그룹 생성/수정/삭제', () => {
  test('관리자는 그룹 보드를 만든다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await assertSucceeds(
      setDoc(doc(verified(ALICE), 'boards/gb1'), groupBoard(GID, { minRole: 'editor' })),
    );
  });

  // 필수 검증 3 — editor가 보드를 만들지 못한다(admin만).
  test('editor는 그룹 보드를 만들지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await assertFails(
      setDoc(doc(verified(ALICE), 'boards/gb1'), groupBoard(GID, { minRole: 'editor' })),
    );
  });

  // 필수 검증 4 — ownerId와 groupId가 어긋난 보드 생성이 거부된다.
  test('ownerId가 groupId와 어긋나면(다른 그룹 접두사) 거부된다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await assertFails(
      setDoc(doc(verified(ALICE), 'boards/gb1'),
        groupBoard(GID, { ownerId: 'group:other-group' })),
    );
  });

  // 필수 검증 5 — minRole이 유효하지 않은 보드 생성이 거부된다.
  test('minRole이 유효하지 않으면(오타) 보드 생성이 거부된다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await assertFails(
      setDoc(doc(verified(ALICE), 'boards/gb1'), groupBoard(GID, { minRole: 'Admin' })),
    );
  });

  test('관리자가 아니면 그룹 보드를 수정하지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('boards/gb1', groupBoard(GID));
    await assertFails(
      updateDoc(doc(verified(ALICE), 'boards/gb1'), { name: 'renamed' }),
    );
  });

  test('관리자는 그룹 보드의 minRole(공개범위)을 바꾼다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'viewer' }));
    await assertSucceeds(
      updateDoc(doc(verified(ALICE), 'boards/gb1'), { minRole: 'admin' }),
    );
  });

  // 필수 검증 6 — 그룹 보드의 groupId를 다른 그룹으로 바꾸는 update가
  // 거부된다.
  test('그룹 보드의 groupId를 다른 그룹으로 바꾸는 update는 거부된다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed(`groups/other-group/members/${ALICE}`, membership(ALICE, 'other-group', 'admin'));
    await seed('boards/gb1', groupBoard(GID));
    await assertFails(
      updateDoc(doc(verified(ALICE), 'boards/gb1'), { groupId: 'other-group' }),
    );
  });

  test('관리자는 그룹 보드를 삭제한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed('boards/gb1', groupBoard(GID));
    await assertSucceeds(deleteDoc(doc(verified(ALICE), 'boards/gb1')));
  });

  test('관리자가 아니면 그룹 보드를 삭제하지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('boards/gb1', groupBoard(GID));
    await assertFails(deleteDoc(doc(verified(ALICE), 'boards/gb1')));
  });
});

describe('tasks — 그룹 생성/읽기/수정/삭제', () => {
  // 필수 검증 1 — viewer가 태스크를 만들지 못한다.
  test('viewer는 그룹 태스크를 만들지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'viewer'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'viewer' }));
    await assertFails(
      setDoc(doc(verified(ALICE), 'tasks/t1'), groupTask(GID, { minRole: 'viewer' })),
    );
  });

  test('editor는 그룹 태스크를 만든다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'viewer' }));
    await assertSucceeds(
      setDoc(doc(verified(ALICE), 'tasks/t1'), groupTask(GID, { minRole: 'viewer' })),
    );
  });

  // 필수 검증 7 — 태스크 생성 시 minRole이 보드와 다르면 거부되는가.
  test('태스크의 minRole이 보드의 minRole과 다르면 생성이 거부된다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'viewer' }));
    await assertFails(
      setDoc(doc(verified(ALICE), 'tasks/t1'), groupTask(GID, { minRole: 'editor' })),
    );
  });

  // Plan 03 Task 13.5 필수 검증 3 — `TaskRepositoryFirebase.addGroupTask`가
  // 실제로 쓰는 문서 모양(위 groupTask()와 달리 선택 필드를 **명시적
  // null**로 채운다 — `Task.toFirestore()`가 그렇게 쓴다)이 규칙을
  // 통과하는가. 위의 "editor는 그룹 태스크를 만든다"는 손으로 지어낸
  // 최소 모양이라, 이 테스트가 코드가 실제로 보내는 모양을 확인하는
  // 첫 검증이다.
  test('Dart 코드가 쓰는 그대로의 모양(옵션 필드 명시적 null 포함)이 '
    + '통과한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'viewer' }));
    await assertSucceeds(
      setDoc(doc(verified(ALICE), 'tasks/t1'), groupTask(GID, {
        minRole: 'viewer',
        // Task.toFirestore()가 항상 명시적으로 쓰는 선택 필드들.
        startDate: null,
        dueDate: null,
        updatedAt: null,
        recurrence: null,
        recurrenceUntil: null,
      })),
    );
  });

  // Plan 03 Task 13.5 필수 검증 5 — minRole이 보드와 다르면(이번엔 반대
  // 방향, admin이 editor 보드에 admin 태스크를 만드는 시도) 여전히
  // 거부되는가. UI는 보드에서 복사하므로 정상 경로에서는 안 일어나지만,
  // 그 보장이 실제로 서 있는지 코드가 보낼 만한 다른 방향의 불일치로도
  // 확인한다.
  test('admin이 만들어도 태스크의 minRole이 보드와 다르면 거부된다',
    async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'editor' }));
    await assertFails(
      setDoc(doc(verified(ALICE), 'tasks/t1'), groupTask(GID, { minRole: 'admin' })),
    );
  });

  // 필수 검증 2 — editor가 minRole:'admin' 보드의 태스크를 읽지 못한다.
  test('editor는 minRole:admin인 태스크를 읽지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('tasks/t1', groupTask(GID, { minRole: 'admin' }));
    await assertFails(getDoc(doc(verified(ALICE), 'tasks/t1')));
  });

  test('admin은 minRole:admin인 태스크를 읽는다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed('tasks/t1', groupTask(GID, { minRole: 'admin' }));
    await assertSucceeds(getDoc(doc(verified(ALICE), 'tasks/t1')));
  });

  test('비멤버는 그룹 태스크를 읽지 못한다', async () => {
    await seed('tasks/t1', groupTask(GID, { minRole: 'viewer' }));
    await assertFails(getDoc(doc(verified(BOB), 'tasks/t1')));
  });

  test('editor는 자기 권한 안의 그룹 태스크를 수정한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('tasks/t1', groupTask(GID, { minRole: 'viewer' }));
    await assertSucceeds(
      updateDoc(doc(verified(ALICE), 'tasks/t1'), { title: 'renamed' }),
    );
  });

  test('editor는 minRole:admin인 태스크를 수정하지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('tasks/t1', groupTask(GID, { minRole: 'admin' }));
    await assertFails(
      updateDoc(doc(verified(ALICE), 'tasks/t1'), { title: 'renamed' }),
    );
  });

  test('viewer는 그룹 태스크를 수정하지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'viewer'));
    await seed('tasks/t1', groupTask(GID, { minRole: 'viewer' }));
    await assertFails(
      updateDoc(doc(verified(ALICE), 'tasks/t1'), { title: 'renamed' }),
    );
  });

  test('그룹 태스크의 groupId를 다른 그룹으로 바꾸는 update는 거부된다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed(`groups/other-group/members/${ALICE}`, membership(ALICE, 'other-group', 'editor'));
    await seed('tasks/t1', groupTask(GID, { minRole: 'viewer' }));
    await assertFails(
      updateDoc(doc(verified(ALICE), 'tasks/t1'), { groupId: 'other-group' }),
    );
  });

  // 코드 리뷰로 발견된 수정 — 이 테스트는 원래
  // "editor는(자기 권한 안에서) 태스크의 minRole을 바꿀 수 있다"로 성공을
  // 기대했다. 그 기대가 틀렸다: editor가 태스크의 minRole을 'viewer'로
  // 낮추면, 그 태스크는 where('minRole','in',['viewer']) 쿼리를 통과해
  // 그 보드를 전혀 볼 수 없는 viewer에게까지 보인다 — 자신이 가진 접근을
  // 갖지 않은 사람에게 내준 것이다. minRole을 바꾸는 것 자체를 admin의
  // 결정으로 묶는 것이 아래 네 테스트다(위 세 번째 필수 검증 1·2·3).
  test('editor가 minRole을 바꾸지 않는 수정(제목만)은 된다 — 필수 검증 1', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('tasks/t1', groupTask(GID, { minRole: 'editor' }));
    await assertSucceeds(
      updateDoc(doc(verified(ALICE), 'tasks/t1'), { title: 'renamed' }),
    );
  });

  // 필수 검증 2 — 이것이 그 누수다. editor가 minRole을 'editor'에서
  // 'viewer'로 **낮추는** 것은 자기보다 권한이 낮은 사람에게 접근을
  // 내주는 일이라 거부돼야 한다.
  test('editor가 태스크의 minRole을 editor에서 viewer로 낮추는 것은 거부된다 — 누수 차단', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('tasks/t1', groupTask(GID, { minRole: 'editor' }));
    await assertFails(
      updateDoc(doc(verified(ALICE), 'tasks/t1'), { minRole: 'viewer' }),
    );
  });

  // 필수 검증 3 — 높이는 쪽도 같은 절(clause)이 막는다. 기밀성 문제는
  // 아니지만(숨기는 것은 되돌릴 수 있다) "공개범위를 바꾸는 것은 admin의
  // 결정"이라는 원칙은 방향을 가리지 않는다.
  test('editor가 태스크의 minRole을 editor에서 admin으로 높이는 것도 거부된다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('tasks/t1', groupTask(GID, { minRole: 'editor' }));
    await assertFails(
      updateDoc(doc(verified(ALICE), 'tasks/t1'), { minRole: 'admin' }),
    );
  });

  // 필수 검증 4 — admin은 양방향 다 된다. Task 12의 보드 공개범위 일괄
  // 수정이 여기 의존한다.
  test('admin은 태스크의 minRole을 낮출 수도 높일 수도 있다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed('tasks/t1', groupTask(GID, { minRole: 'editor' }));
    await assertSucceeds(
      updateDoc(doc(verified(ALICE), 'tasks/t1'), { minRole: 'viewer' }),
    );
    await seed('tasks/t2', groupTask(GID, { minRole: 'editor' }));
    await assertSucceeds(
      updateDoc(doc(verified(ALICE), 'tasks/t2'), { minRole: 'admin' }),
    );
  });

  test('editor는 자기 권한 안의 그룹 태스크를 지운다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('tasks/t1', groupTask(GID, { minRole: 'viewer' }));
    await assertSucceeds(deleteDoc(doc(verified(ALICE), 'tasks/t1')));
  });

  test('viewer는 그룹 태스크를 지우지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'viewer'));
    await seed('tasks/t1', groupTask(GID, { minRole: 'viewer' }));
    await assertFails(deleteDoc(doc(verified(ALICE), 'tasks/t1')));
  });
});

describe('taskHistory — 그룹 생성(재기록 포함)/읽기/삭제', () => {
  test('editor는 그룹 히스토리를 만든다(최초 전진 패스)', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'viewer' }));
    await assertSucceeds(
      setDoc(doc(verified(ALICE), 'taskHistory/s1_20261201'),
        groupHistory(GID, { minRole: 'viewer' })),
    );
  });

  test('히스토리의 minRole이 보드와 다르면 생성이 거부된다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'viewer' }));
    await assertFails(
      setDoc(doc(verified(ALICE), 'taskHistory/s1_20261201'),
        groupHistory(GID, { minRole: 'admin' })),
    );
  });

  test('viewer는 그룹 히스토리를 만들지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'viewer'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'viewer' }));
    await assertFails(
      setDoc(doc(verified(ALICE), 'taskHistory/s1_20261201'),
        groupHistory(GID, { minRole: 'viewer' })),
    );
  });

  test('editor는 같은 occurrence를 다시 쓴다(전진 패스의 재기록 경로)', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('taskHistory/s1_20261201', groupHistory(GID, { minRole: 'viewer', done: false }));
    await assertSucceeds(
      setDoc(doc(verified(ALICE), 'taskHistory/s1_20261201'),
        groupHistory(GID, { minRole: 'viewer', done: true })),
    );
  });

  test('editor는 minRole:admin인 히스토리를 읽지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('taskHistory/s1_20261201', groupHistory(GID, { minRole: 'admin' }));
    await assertFails(getDoc(doc(verified(ALICE), 'taskHistory/s1_20261201')));
  });

  // tasks와 같은 네 가지 — 필수 검증 5(taskHistory도 tasks와 같은 문턱).
  test('editor가 minRole을 바꾸지 않는 재기록(done만)은 된다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('taskHistory/s1_20261201', groupHistory(GID, { minRole: 'editor', done: false }));
    await assertSucceeds(
      setDoc(doc(verified(ALICE), 'taskHistory/s1_20261201'),
        groupHistory(GID, { minRole: 'editor', done: true })),
    );
  });

  test('editor가 히스토리의 minRole을 editor에서 viewer로 낮추는 것은 거부된다 — 누수 차단', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('taskHistory/s1_20261201', groupHistory(GID, { minRole: 'editor' }));
    await assertFails(
      setDoc(doc(verified(ALICE), 'taskHistory/s1_20261201'),
        groupHistory(GID, { minRole: 'viewer' })),
    );
  });

  test('editor가 히스토리의 minRole을 editor에서 admin으로 높이는 것도 거부된다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('taskHistory/s1_20261201', groupHistory(GID, { minRole: 'editor' }));
    await assertFails(
      setDoc(doc(verified(ALICE), 'taskHistory/s1_20261201'),
        groupHistory(GID, { minRole: 'admin' })),
    );
  });

  test('admin은 히스토리의 minRole을 낮출 수도 높일 수도 있다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed('taskHistory/s1_20261201', groupHistory(GID, { minRole: 'editor' }));
    await assertSucceeds(
      setDoc(doc(verified(ALICE), 'taskHistory/s1_20261201'),
        groupHistory(GID, { minRole: 'viewer' })),
    );
    await seed('taskHistory/s2_20261201', groupHistory(GID, { minRole: 'editor' }));
    await assertSucceeds(
      setDoc(doc(verified(ALICE), 'taskHistory/s2_20261201'),
        groupHistory(GID, { minRole: 'admin' })),
    );
  });

  test('viewer는 그룹 히스토리를 지우지 못한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'viewer'));
    await seed('taskHistory/s1_20261201', groupHistory(GID, { minRole: 'viewer' }));
    await assertFails(deleteDoc(doc(verified(ALICE), 'taskHistory/s1_20261201')));
  });

  test('editor는 자기 권한 안의 그룹 히스토리를 지운다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('taskHistory/s1_20261201', groupHistory(GID, { minRole: 'viewer' }));
    await assertSucceeds(deleteDoc(doc(verified(ALICE), 'taskHistory/s1_20261201')));
  });
});

// 필수 검증 8은 이 describe가 아니라 커맨드로 확인한다 —
// `git diff 027e2a8 HEAD -- firestore_rules_test/rules.test.mjs | grep '^-' | grep -v '^---'`
// 가 비어야 한다(이 파일의 기존 59개 테스트를 한 줄도 고치지 않았다는 뜻).

describe('규칙 조회 제한 — tasks 컬렉션 재확인 (Task 6)', () => {
  // 필수 검증 9 — where('groupId','==',G).where('minRole','in',[...])가
  // 문서 20개에서 통과하는가. boards에서 이미 확인한 스파이크를 tasks
  // 컬렉션의 실제 쓰기 규칙 위에서 다시 확인한다 — tasks는 Task 6 전에는
  // 그룹 쓰기 규칙이 없어 이 모양의 쿼리를 만들 수조차 없었다.
  test('같은 그룹 태스크 20개 쿼리가 minRole 필터와 함께 통과한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'viewer' }));
    for (let i = 0; i < 20; i++) {
      await seed(`tasks/gt${i}`, groupTask(GID, { minRole: 'viewer' }));
    }

    const db = verified(ALICE);
    const q = query(
      collection(db, 'tasks'),
      where('groupId', '==', GID),
      where('minRole', 'in', ['viewer', 'editor']),
    );
    const snap = await assertSucceeds(getDocs(q));
    assert.equal(snap.size, 20);
  });

  // 필수 검증 10 — minRole 필터 없는 쿼리가 거부되는가. 접근 조건임을
  // tasks 컬렉션에서도 고정한다.
  test('minRole 필터를 뺀 tasks 쿼리는 문서가 있어도 거부된다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('tasks/gt1', groupTask(GID, { minRole: 'viewer' }));

    const db = verified(ALICE);
    await assertFails(getDocs(query(
      collection(db, 'tasks'),
      where('groupId', '==', GID),
    )));
  });
});

// Plan 03 Task 12 — 보드 공개범위 일괄 수정의 **접근 변화가 실제인지**.
// `fake_cloud_firestore`는 규칙을 모르므로(클래스 머리말들이 반복해서
// 말하는 것), "바꾼 직후 editor의 쿼리가 실제로 그 태스크를 못 받는가"는
// 에뮬레이터에서만 증명할 수 있다 — 이 describe가 그 증거다.
describe('보드 공개범위를 좁히면 editor의 그룹 쿼리가 실제로 그 태스크를 못 받는다 (Task 12)', () => {
  test('admin이 태스크의 minRole을 editor에서 admin으로 올리면, editor의 목록 쿼리에서 사라진다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'admin'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'editor' }));
    await seed('tasks/gt1', groupTask(GID, { minRole: 'editor' }));

    // editor(ALICE)가 실제로 쓰는 쿼리 모양 — `GroupRole.editor.
    // allowedMinRoleNames`는 ['viewer','editor']뿐이다('admin'을 넣으면
    // ALICE 자신은 그 값을 가진 문서에 접근할 수 없어 쿼리 전체가
    // 거부된다 — 역할이 허용하는 것보다 넓게 묻는 쿼리 자체가 잘못이다).
    const editorQuery = (db) => query(
      collection(db, 'tasks'),
      where('groupId', '==', GID),
      where('minRole', 'in', ['viewer', 'editor']),
    );

    // 좁히기 전 — editor의 쿼리가 이 태스크를 받는다. 이 단정이 없으면
    // 아래 "사라졌다"는 주장이 "애초에 안 보였다"와 구분되지 않는다.
    const before = await assertSucceeds(getDocs(editorQuery(verified(ALICE))));
    assert.equal(before.size, 1);

    // `SetBoardVisibilityUseCase`가 하는 바로 그 쓰기 — admin이 태스크의
    // minRole을 올린다(여기서는 보드 자체는 건드리지 않는다. 이 테스트의
    // 관심사는 "태스크 쪽 쓰기 하나가 실제로 접근을 바꾸는가"다).
    await assertSucceeds(
      updateDoc(doc(verified(BOB), 'tasks/gt1'), { minRole: 'admin' }),
    );

    // ALICE의 **같은** 쿼리를 다시 돌린다 — 이제 'admin'으로 좁혀진
    // 문서는 이 whereIn(['viewer','editor'])에서 걸러진다.
    const after = await assertSucceeds(getDocs(editorQuery(verified(ALICE))));
    assert.equal(after.size, 0, 'admin 전용으로 좁힌 태스크가 editor에게 더는 보이면 안 된다');

    // 단건 읽기도 같은 방향으로 막힌다 — 쿼리만 막고 get()은 열려 있으면
    // 그 자체가 또 다른 누수다.
    await assertFails(getDoc(doc(verified(ALICE), 'tasks/gt1')));
  });

  test('같은 변화를 taskHistory에도 — admin이 올리면 editor의 쿼리에서 사라진다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'admin'));
    await seed('taskHistory/s1_20261207', groupHistory(GID, { minRole: 'editor' }));

    const before = await assertSucceeds(getDocs(query(
      collection(verified(ALICE), 'taskHistory'),
      where('groupId', '==', GID),
      where('minRole', 'in', ['viewer', 'editor']),
    )));
    assert.equal(before.size, 1);

    await assertSucceeds(
      updateDoc(doc(verified(BOB), 'taskHistory/s1_20261207'), { minRole: 'admin' }),
    );

    const after = await assertSucceeds(getDocs(query(
      collection(verified(ALICE), 'taskHistory'),
      where('groupId', '==', GID),
      where('minRole', 'in', ['viewer', 'editor']),
    )));
    assert.equal(after.size, 0, 'admin 전용으로 좁힌 히스토리가 editor에게 더는 보이면 안 된다');
  });
});

// Plan 03 Task 7 — 그룹 범위 쿼리(Repository의 watchGroupBoards·
// watchGroupTasks·watchGroupHistory).
//
// boards(스파이크 섹션)와 tasks(위 describe)는 이미 "minRole 필터 없는
// 쿼리가 거부되는가"를 확인했다 — taskHistory만 그 확인이 없었다. Task 6이
// taskHistory의 그룹 생성/읽기/삭제 규칙은 채웠지만, list 쿼리 모양에서
// 스파이크의 전제가 성립하는지는 아직 아무 테스트도 보지 않았다. 여기서
// 채운다. boards·tasks와 중복하지 않는다 — 그 둘은 위에서 이미 확인했다.
describe('규칙 조회 제한 — taskHistory 컬렉션 재확인 (Task 7)', () => {
  // 같은 그룹 히스토리 20개 쿼리가 minRole 필터와 함께 통과하는가.
  // boards·tasks에서 이미 확인한 스파이크를 taskHistory의 실제 쓰기 규칙
  // 위에서 다시 확인한다.
  test('같은 그룹 히스토리 20개 쿼리가 minRole 필터와 함께 통과한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    for (let i = 0; i < 20; i++) {
      await seed(`taskHistory/gh${i}`, groupHistory(GID, {
        minRole: 'viewer',
        seriesId: `s${i}`,
      }));
    }

    const db = verified(ALICE);
    const q = query(
      collection(db, 'taskHistory'),
      where('groupId', '==', GID),
      where('minRole', 'in', ['viewer', 'editor']),
    );
    const snap = await assertSucceeds(getDocs(q));
    assert.equal(snap.size, 20);
  });

  // minRole 필터 없는 쿼리가 거부되는가 — 접근 조건임을 taskHistory
  // 컬렉션에서도 고정한다(Task 7 필수 검증 2).
  test('minRole 필터를 뺀 taskHistory 쿼리는 문서가 있어도 거부된다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('taskHistory/gh1', groupHistory(GID, { minRole: 'viewer' }));

    const db = verified(ALICE);
    await assertFails(getDocs(query(
      collection(db, 'taskHistory'),
      where('groupId', '==', GID),
    )));
  });

  // occurrenceDate 범위까지 더한 실제 watchGroupHistory 쿼리 모양도
  // 통과하는가 — groupId 동등 + minRole whereIn + occurrenceDate 범위 셋을
  // 한 쿼리에 같이 건다(TaskHistoryRepositoryFirebase._groupRangeQuery와
  // 같은 모양).
  test('groupId + minRole + occurrenceDate 범위를 같이 건 쿼리도 통과한다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'editor'));
    await seed('taskHistory/gh-in', groupHistory(GID, {
      minRole: 'viewer',
      occurrenceDate: new Date(2026, 11, 7),
    }));
    await seed('taskHistory/gh-out', groupHistory(GID, {
      minRole: 'viewer',
      seriesId: 's2',
      occurrenceDate: new Date(2026, 10, 30),
    }));

    const db = verified(ALICE);
    const q = query(
      collection(db, 'taskHistory'),
      where('groupId', '==', GID),
      where('minRole', 'in', ['viewer', 'editor']),
      where('occurrenceDate', '>=', new Date(2026, 11, 1)),
      where('occurrenceDate', '<=', new Date(2026, 11, 31)),
    );
    const snap = await assertSucceeds(getDocs(q));
    assert.equal(snap.size, 1);
  });
});

// Plan 03 Task 15 — 그룹 삭제·계정 탈퇴의 연쇄.
//
// 지금까지의 모든 describe는 "이 한 번의 쓰기가 되는가/안 되는가"를
// 본다. 여기서는 **여러 쓰기를 특정 순서로 실행했을 때 그 순서 자체가
// 규칙에 의해 강제되는가**를 본다 — `DeleteGroupWithContentUseCase`의
// 머리말이 설명하는 비대칭(소유자 자신의 멤버 문서는 그룹 문서가 사라진
// 뒤에만 지울 수 있다)은 Dart 코드를 아무리 읽어도 보이지 않고, 실제
// 요청을 순서대로 쏴 봐야만 드러난다.
describe('그룹 삭제·계정 탈퇴의 연쇄 (Task 15)', () => {
  // 필수 검증 2 — 순서를 유발 실패로 증명한다.
  //
  // 이 테스트가 이 섹션의 핵심이다. `isGroupOwner(gid, uid)`는 그룹
  // 문서를 `get()`으로 본다 — 그룹 문서가 아직 있고 그 ownerId가 uid와
  // 같으면 참이고, 멤버 삭제 규칙의 `!isGroupOwner(gid, uid)`가 거짓이
  // 되어 **소유자 자신의 멤버 문서 삭제는 그룹 문서가 남아 있는 동안
  // 항상 거부된다.** 그룹 문서를 지운 뒤에는 `exists(...)`가 거짓이 되어
  // 그제서야 허용된다. 두 호출을 **같은 테스트, 같은 상태 위에서** 순서만
  // 바꿔 돌려 그 비대칭을 직접 보여준다 — 대조군 없이 "된다"만 보면
  // 이 비대칭이 실제로 작동하고 있다는 증거가 안 된다.
  test(
    '소유자 자신의 멤버 문서는 그룹 문서가 있는 동안 못 지운다 — ' +
      '그룹 문서를 지운 뒤에는 지울 수 있다',
    async () => {
      await seed(`groups/${GID}`, groupDoc(ALICE));
      await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));

      // 대조군: 그룹 문서가 아직 있다. admin이어도, 본인이어도 안 된다.
      await assertFails(
        deleteDoc(doc(verified(ALICE), `groups/${GID}/members/${ALICE}`)),
      );

      // 그룹 문서를 지운다 — 소유자만 할 수 있는 그 삭제.
      await assertSucceeds(deleteDoc(doc(verified(ALICE), `groups/${GID}`)));

      // 이제는 된다 — exists(groups/{gid})가 거짓이라 isGroupOwner도
      // 거짓, !isGroupOwner가 참이 된다.
      await assertSucceeds(
        deleteDoc(doc(verified(ALICE), `groups/${GID}/members/${ALICE}`)),
      );
    },
  );

  // 위와 같은 비대칭을 반대로도 고정한다 — 그룹 문서가 사라지기 **전**
  // 상태만 떼어 놓고 봐도 똑같이 거부돼야, 위 테스트의 첫 단정이 "어쩌다
  // 통과한 것"이 아니라 재현 가능한 규칙임을 보여준다. 관리자가 남의
  // 관점에서 시도해도(소유자 본인이 아니어도) 마찬가지다.
  test('다른 관리자도 소유자의 멤버 문서를 그룹이 있는 동안은 못 지운다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'admin'));

    await assertFails(
      deleteDoc(doc(verified(BOB), `groups/${GID}/members/${ALICE}`)),
    );
  });

  // 필수 검증 1 — 그룹 삭제 후 보드·태스크·히스토리·멤버 문서가 하나도
  // 남지 않는다. `DeleteGroupWithContentUseCase`가 실제로 호출하는 순서
  // (히스토리 → 태스크 → 보드 → 다른 멤버 → 그룹 문서 → 소유자 자신의
  // 멤버 문서) 그대로, 매 단계를 `assertSucceeds`로 확인하면서 돌린다 —
  // 이 연쇄가 규칙 위에서 끝까지 막히지 않고 간다는 것 자체가 핵심이다.
  test('그룹 삭제 연쇄를 실제 순서로 끝까지 돌리면 전부 지워진다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'editor'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'viewer' }));
    await seed('tasks/gt1', groupTask(GID, { minRole: 'viewer' }));
    await seed('taskHistory/gh1', groupHistory(GID, { minRole: 'viewer' }));

    const db = verified(ALICE);
    await assertSucceeds(deleteDoc(doc(db, 'taskHistory/gh1')));
    await assertSucceeds(deleteDoc(doc(db, 'tasks/gt1')));
    await assertSucceeds(deleteDoc(doc(db, 'boards/gb1')));
    await assertSucceeds(deleteDoc(doc(db, `groups/${GID}/members/${BOB}`)));
    await assertSucceeds(deleteDoc(doc(db, `groups/${GID}`)));
    await assertSucceeds(deleteDoc(doc(db, `groups/${GID}/members/${ALICE}`)));

    // 규칙을 우회해 raw로 확인한다 — 전부 지워졌으니 verified() 경로로는
    // (그룹 문서가 없어 membershipPath도 없다) 더 이상 아무것도 못 읽는다.
    await env.withSecurityRulesDisabled(async (ctx) => {
      const raw = ctx.firestore();
      assert.equal((await getDoc(doc(raw, `groups/${GID}`))).exists(), false);
      assert.equal(
        (await getDoc(doc(raw, `groups/${GID}/members/${ALICE}`))).exists(),
        false,
      );
      assert.equal(
        (await getDoc(doc(raw, `groups/${GID}/members/${BOB}`))).exists(),
        false,
      );
      assert.equal((await getDoc(doc(raw, 'boards/gb1'))).exists(), false);
      assert.equal((await getDoc(doc(raw, 'tasks/gt1'))).exists(), false);
      assert.equal((await getDoc(doc(raw, 'taskHistory/gh1'))).exists(), false);
    });
  });

  // 필수 검증 3 — 다른 그룹은 건드리지 않는다. 같은 모양의 두 번째 그룹을
  // 심고, 첫 그룹만 지운 뒤 두 번째가 전부 그대로인지 그 소유자(CAROL)
  // 시점에서 직접 읽어 확인한다.
  test('다른 그룹의 보드·태스크·히스토리·멤버는 그대로다', async () => {
    const CAROL = 'carol-uid';
    const GID2 = 'g2';

    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'viewer' }));
    await seed('tasks/gt1', groupTask(GID, { minRole: 'viewer' }));
    await seed('taskHistory/gh1', groupHistory(GID, { minRole: 'viewer' }));

    await seed(`groups/${GID2}`, groupDoc(CAROL));
    await seed(`groups/${GID2}/members/${CAROL}`, membership(CAROL, GID2, 'admin'));
    await seed('boards/gb2', groupBoard(GID2, { minRole: 'viewer' }));
    await seed('tasks/gt2', groupTask(GID2, { minRole: 'viewer', boardId: 'gb2' }));
    await seed('taskHistory/gh2', groupHistory(GID2, { minRole: 'viewer', boardId: 'gb2' }));

    const db = verified(ALICE);
    await assertSucceeds(deleteDoc(doc(db, 'taskHistory/gh1')));
    await assertSucceeds(deleteDoc(doc(db, 'tasks/gt1')));
    await assertSucceeds(deleteDoc(doc(db, 'boards/gb1')));
    await assertSucceeds(deleteDoc(doc(db, `groups/${GID}`)));
    await assertSucceeds(deleteDoc(doc(db, `groups/${GID}/members/${ALICE}`)));

    const carolDb = verified(CAROL);
    await assertSucceeds(getDoc(doc(carolDb, `groups/${GID2}`)));
    await assertSucceeds(getDoc(doc(carolDb, 'boards/gb2')));
    await assertSucceeds(getDoc(doc(carolDb, 'tasks/gt2')));
    await assertSucceeds(getDoc(doc(carolDb, 'taskHistory/gh2')));
    await assertSucceeds(
      getDoc(doc(carolDb, `groups/${GID2}/members/${CAROL}`)),
    );
  });

  // 필수 검증 4 — 개인 보드·태스크를 건드리지 않는다. 그룹 연쇄가 지우는
  // 것은 `ownerId == "group:<gid>"` 문서뿐이고, 개인 문서(`ownerId == uid`)
  // 는 애초에 이 연쇄가 쿼리하는 범위 밖이다 — 그것을 직접 보여준다.
  test('개인 보드·태스크는 그대로다', async () => {
    await seed(`groups/${GID}`, groupDoc(ALICE));
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed('boards/gb1', groupBoard(GID, { minRole: 'viewer' }));
    await seed('boards/pb1', board(ALICE, { name: 'personal' }));
    await seed('tasks/pt1', task(ALICE, { boardId: 'pb1' }));

    const db = verified(ALICE);
    await assertSucceeds(deleteDoc(doc(db, 'boards/gb1')));
    await assertSucceeds(deleteDoc(doc(db, `groups/${GID}`)));
    await assertSucceeds(deleteDoc(doc(db, `groups/${GID}/members/${ALICE}`)));

    await assertSucceeds(getDoc(doc(db, 'boards/pb1')));
    await assertSucceeds(getDoc(doc(db, 'tasks/pt1')));
  });

  // 필수 검증 5 — 멤버일 뿐인 사람이 탈퇴하면 자기 멤버 문서만 사라지고
  // 그룹·보드는 그대로다. 소유자가 아니므로 `isGroupOwner`가 거짓이라
  // 그룹 문서의 존재 여부와 무관하게(애초에 제약이 걸리지 않는다) 바로
  // 지울 수 있다 — 소유자 쪽과 대조되는 지점이다.
  test('멤버일 뿐인 사람이 나가면 자기 멤버 문서만 사라지고 그룹·보드는 그대로다',
    async () => {
      await seed(`groups/${GID}`, groupDoc(ALICE));
      await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
      await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'editor'));
      await seed('boards/gb1', groupBoard(GID, { minRole: 'viewer' }));

      await assertSucceeds(
        deleteDoc(doc(verified(BOB), `groups/${GID}/members/${BOB}`)),
      );

      await assertSucceeds(getDoc(doc(verified(ALICE), `groups/${GID}`)));
      await assertSucceeds(getDoc(doc(verified(ALICE), 'boards/gb1')));
      await assertSucceeds(
        getDoc(doc(verified(ALICE), `groups/${GID}/members/${ALICE}`)),
      );
    });

  // 그룹 삭제 후 전 멤버(BOB)의 "내 그룹 목록"(collectionGroup('members')
  // .where('uid','==',BOB)) — GroupRepository.watchMyGroups/loadMyGroups가
  // 쓰는 바로 그 쿼리 — 가 더는 이 그룹을 나열하지 않는다. BOB의 멤버
  // 문서 자체가 연쇄의 "다른 멤버" 단계에서 지워지므로, 쿼리 결과에서
  // 그 문서 자체가 사라진다.
  test('그룹 삭제 후 전 멤버의 "내 그룹" collectionGroup 쿼리에 더는 뜨지 않는다',
    async () => {
      await seed(`groups/${GID}`, groupDoc(ALICE));
      await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
      await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'editor'));

      // 지우기 전 — BOB에게 이 그룹이 보인다(대조군).
      const before = await assertSucceeds(getDocs(
        query(collectionGroup(verified(BOB), 'members'), where('uid', '==', BOB)),
      ));
      assert.equal(before.size, 1);

      const db = verified(ALICE);
      await assertSucceeds(deleteDoc(doc(db, `groups/${GID}/members/${BOB}`)));
      await assertSucceeds(deleteDoc(doc(db, `groups/${GID}`)));
      await assertSucceeds(deleteDoc(doc(db, `groups/${GID}/members/${ALICE}`)));

      const after = await assertSucceeds(getDocs(
        query(collectionGroup(verified(BOB), 'members'), where('uid', '==', BOB)),
      ));
      assert.equal(after.size, 0, '탈퇴·삭제된 멤버 문서는 더 이상 쿼리에 잡히면 안 된다');
    });

  // `BoardRepository.deleteByGroup`·`TaskRepository.deleteByGroup`·
  // `TaskHistoryRepository.deleteByGroup`이 실제로 쓰는 쿼리 모양(groupId
  // 동등 + minRole whereIn — admin 범위라 셋 전부)이 LIST 쿼리로도
  // 통과하는가. 단건 delete(위 테스트들)는 매번 특정 문서 하나를 가리켜
  // 이 "쿼리 자체의 모양"을 보지 못한다 — 쿼리는 문서가 아니라 필터로
  // 검증되므로 별도로 확인해야 한다.
  test('admin 범위(minRole 셋 전부)로 그룹의 보드·태스크·히스토리를 쿼리로 전부 찾는다',
    async () => {
      await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
      await seed('boards/gb-v', groupBoard(GID, { minRole: 'viewer' }));
      await seed('boards/gb-e', groupBoard(GID, { minRole: 'editor' }));
      await seed('boards/gb-a', groupBoard(GID, { minRole: 'admin' }));
      await seed('tasks/gt-v', groupTask(GID, { minRole: 'viewer' }));
      await seed('tasks/gt-a', groupTask(GID, { minRole: 'admin' }));
      await seed('taskHistory/gh-v', groupHistory(GID, { minRole: 'viewer' }));
      await seed('taskHistory/gh-a', groupHistory(GID, { minRole: 'admin' }));

      const db = verified(ALICE);
      const adminMinRoles = ['viewer', 'editor', 'admin'];

      const boardsSnap = await assertSucceeds(getDocs(query(
        collection(db, 'boards'),
        where('groupId', '==', GID),
        where('minRole', 'in', adminMinRoles),
      )));
      assert.equal(boardsSnap.size, 3);

      const tasksSnap = await assertSucceeds(getDocs(query(
        collection(db, 'tasks'),
        where('groupId', '==', GID),
        where('minRole', 'in', adminMinRoles),
      )));
      assert.equal(tasksSnap.size, 2);

      const historySnap = await assertSucceeds(getDocs(query(
        collection(db, 'taskHistory'),
        where('groupId', '==', GID),
        where('minRole', 'in', adminMinRoles),
      )));
      assert.equal(historySnap.size, 2);
    });

  // **발견된 기존 위험(Task 12).** `TaskRepositoryFirebase.
  // updateMinRoleByBoard`·`TaskHistoryRepositoryFirebase.updateMinRoleByBoard`
  // 는 `where('ownerId','==',groupOwnerId(gid)).where('boardId','==',boardId)`
  // 로 쿼리한다 — `groupId`도 `minRole`도 걸지 않는다. 위 설명대로
  // `ownerId` 동등만으로는 `isGroupDoc(resource.data) &&
  // hasRole(resource.data.groupId, resource.data.minRole)` 쪽을 증명할
  // 길이 없다(groupId·minRole 둘 다 쿼리로 묶이지 않는다). 이 테스트가
  // 그 쿼리 모양을 그대로 재현해 실제로 거부되는지 확인한다 — 이 Task의
  // 범위(Task 12 코드 수정)는 아니므로 **고치지 않고 보고만 한다.**
  test(
    '[발견] ownerId만으로 그룹 쿼리하면 거부된다 — Task 12의 updateMinRoleByBoard가 쓰는 모양',
    async () => {
      await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
      await seed('tasks/gt1', groupTask(GID, { minRole: 'viewer', boardId: 'gb1' }));

      const db = verified(ALICE);
      await assertFails(getDocs(query(
        collection(db, 'tasks'),
        where('ownerId', '==', `group:${GID}`),
        where('boardId', '==', 'gb1'),
      )));
    },
  );

  test(
    '고친 모양(groupId + minRole whereIn + boardId)은 admin에게 통과한다',
    async () => {
      // 위 테스트가 고정한 거부를 어떻게 푸는지가 이 테스트다.
      // updateMinRoleByBoard는 언제나 admin이 부르므로 허용 목록이 셋 전부다.
      await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
      await seed('tasks/gt1', groupTask(GID, { minRole: 'viewer', boardId: 'gb1' }));
      await seed('tasks/gt2', groupTask(GID, { minRole: 'admin', boardId: 'gb1' }));

      const db = verified(ALICE);
      const snap = await assertSucceeds(getDocs(query(
        collection(db, 'tasks'),
        where('groupId', '==', GID),
        where('minRole', 'in', ['viewer', 'editor', 'admin']),
        where('boardId', '==', 'gb1'),
      )));
      assert.equal(snap.size, 2, '공개범위와 무관하게 그 보드의 태스크를 전부 찾아야 한다');
    },
  );

  test(
    'editor는 같은 모양을 써도 admin 전용 문서까지 긁지 못한다',
    async () => {
      // 허용 목록을 셋 전부로 넓히는 것은 admin에게만 통하는 일이다.
      // editor가 같은 쿼리를 흉내 내면 거부된다 — 그래서 공개범위 변경이
      // admin 전용이라는 사실이 쿼리 수준에서도 서 있다.
      await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'editor'));
      await seed('tasks/gt1', groupTask(GID, { minRole: 'admin', boardId: 'gb1' }));

      const db = verified(BOB);
      await assertFails(getDocs(query(
        collection(db, 'tasks'),
        where('groupId', '==', GID),
        where('minRole', 'in', ['viewer', 'editor', 'admin']),
        where('boardId', '==', 'gb1'),
      )));
    },
  );
});


// ── 최종 보안 리뷰가 찾은 구멍 두 개 (2026-12-14) ──
//
// 둘 다 규칙과 테스트를 같은 작업에서 같은 가정으로 쓴 탓에 170개
// 테스트가 전부 비껴갔다. 헬퍼(`groupTask`·`groupBoard`)가 언제나 올바른
// `ownerId`를 넣었고, 개인 문서 테스트는 `groupId`를 넣은 적이 없어서
// **두 경로의 이음매**가 한 번도 밟히지 않았다.
describe('최종 리뷰 — 개인 경로로 그룹 문서를 위조하지 못한다', () => {
  // 보호는 **쓰기**에 있다. 읽기에서 소유 표시를 함께 보려 했더니 모든 그룹
  // 쿼리가 터졌다 — Firestore는 list 쿼리를 쿼리의 필터로 구성한 가상 문서에
  // 돌려 검증하고, 그 문서에는 필터가 제약한 필드만 있다. ownerId는 거기
  // 없다. 그래서 위조를 "못 읽게" 하는 대신 "못 만들게" 한다.
  test('남의 그룹 id를 단 개인 소유 태스크는 아예 만들 수 없다', async () => {
    // 공격자는 그 그룹과 아무 관계가 없다 — 멤버 문서도, 초대 코드도 없다.
    // 개인 create가 isOwner만 보던 시절에는 이 쓰기가 통과했고, 그 문서가
    // 그룹의 진짜 멤버들에게 보였다.
    await assertFails(setDoc(doc(verified(BOB), 'tasks/forged'), {
      ownerId: BOB,
      groupId: GID,
      minRole: 'viewer',
      title: 'forged',
      description: '',
      status: 'backlog',
      boardId: 'gb1',
      createdAt: new Date(),
    }));
  });

  test('보드도 같다', async () => {
    await assertFails(setDoc(doc(verified(BOB), 'boards/forged'), {
      ownerId: BOB,
      groupId: GID,
      minRole: 'viewer',
      name: 'forged board',
      createdAt: new Date(),
    }));
  });

  test('히스토리도 같다', async () => {
    await assertFails(setDoc(doc(verified(BOB), 'taskHistory/forged'), {
      ownerId: BOB,
      groupId: GID,
      minRole: 'viewer',
      seriesId: 's1',
      boardId: 'gb1',
      title: 'forged',
      occurrenceDate: new Date(),
      done: false,
    }));
  });

  test('이미 가진 개인 태스크에 나중에 그룹 꼬리표를 붙일 수도 없다', async () => {
    await seed('tasks/mine', task(BOB));
    await assertFails(updateDoc(doc(verified(BOB), 'tasks/mine'), {
      groupId: GID,
      minRole: 'viewer',
    }));
  });

  test('평범한 개인 태스크는 그대로 만들어진다 — 과잉 차단이 아니다', async () => {
    // 1.0.0 문서는 groupId 키가 아예 없고, 1.1의 개인 문서는 명시적 null이다.
    // 둘 다 통과해야 한다 — `is string`을 보는 이유다.
    await assertSucceeds(
      setDoc(doc(verified(BOB), 'tasks/plain'), task(BOB)),
    );
    await assertSucceeds(
      setDoc(doc(verified(BOB), 'tasks/explicit-null'),
             task(BOB, { groupId: null, minRole: null })),
    );
  });
});

describe('최종 리뷰 — 초대 사용 횟수를 올리지 않는 가입은 거부된다', () => {
  test('사용 횟수를 함께 올리지 않는 맨 가입 쓰기는 거부된다', async () => {
    // 이 모양이 1회용 코드로 무제한 가입을 가능하게 했던 구멍이다.
    // 앱은 트랜잭션으로 둘을 묶지만, REST로 직접 쏘면 증가를 생략할 수 있었다.
    await seed('inviteCodes/ONESHOT1', {
      groupId: GID, role: 'editor', createdBy: ALICE,
      expiresAt: new Date(Date.now() + 7 * 864e5),
      maxUses: 1, useCount: 0, revoked: false,
    });

    await assertFails(setDoc(
      doc(verified(BOB), `groups/${GID}/members/${BOB}`),
      { ...membership(BOB, GID, 'editor'), code: 'ONESHOT1' },
    ));
  });

  test('사용 횟수를 함께 올리는 트랜잭션은 통과한다 — 정상 경로는 막히지 않는다', async () => {
    await seed('inviteCodes/ONESHOT2', {
      groupId: GID, role: 'editor', createdBy: ALICE,
      expiresAt: new Date(Date.now() + 7 * 864e5),
      maxUses: 1, useCount: 0, revoked: false,
    });

    const db = verified(BOB);
    await assertSucceeds(runTransaction(db, async (tx) => {
      const inviteRef = doc(db, 'inviteCodes/ONESHOT2');
      const snap = await tx.get(inviteRef);
      tx.set(doc(db, `groups/${GID}/members/${BOB}`),
             { ...membership(BOB, GID, 'editor'), code: 'ONESHOT2' });
      tx.update(inviteRef, { useCount: snap.data().useCount + 1 });
    }));
  });
});

describe('최종 리뷰 — 멤버 문서의 groupId는 불변이다', () => {
  test('관리자가 역할을 바꾸면서 groupId까지 바꿀 수는 없다', async () => {
    await seed(`groups/${GID}/members/${ALICE}`, membership(ALICE, GID, 'admin'));
    await seed(`groups/${GID}/members/${BOB}`, membership(BOB, GID, 'viewer'));

    await assertFails(updateDoc(
      doc(verified(ALICE), `groups/${GID}/members/${BOB}`),
      { role: 'editor', groupId: 'other-group' },
    ));
    // groupId를 그대로 둔 역할 변경은 된다.
    await assertSucceeds(updateDoc(
      doc(verified(ALICE), `groups/${GID}/members/${BOB}`),
      { role: 'editor' },
    ));
  });
});
