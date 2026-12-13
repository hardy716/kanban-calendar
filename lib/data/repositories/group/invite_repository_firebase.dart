import '../shared/retry.dart';
import '../shared/firebase_app_error.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:logging/logging.dart';

import '../../../domain/models/group/group_member.dart';
import '../../../domain/models/group/group_role.dart';
import '../../../domain/models/group/invite_code.dart';
import '../../../utils/result.dart';
import '../../services/firestore_service.dart';
import '../../services/model/group_api_model.dart';
import '../../services/model/invite_api_model.dart';
import 'invite_repository.dart';

/// [InviteRepository]의 Firebase 구현.
///
/// **[join]이 `groups/{gid}/members/{uid}` 문서를 직접 쓴다.** 그 경로는
/// `GroupRepositoryFirebase`도 쓰는 경로지만, 여기서는 그 클래스를
/// import하지 않는다 — `XRepositoryFirebase`를 아는 파일은
/// `config/dependencies.dart` 하나여야 한다(`test/architecture/
/// dependency_rule_test.dart`의 "Repository 구현체를 아는 파일" 규칙).
/// Firestore 컬렉션 경로는 문자열일 뿐 Dart 클래스가 아니므로 그 규칙에
/// 걸리지 않는다. [GroupMember]·`GroupMemberFirestore` 같은 도메인
/// 모델·매퍼는 Repository 구현체가 아니라서 그대로 가져다 쓴다.
///
/// 멤버십 생성이 `GroupRepository`의 공개 계약(`create`·`rename`·
/// `delete`·`setRole`·`removeMember`·`leave`)에 없는 이유도 같다 — 초대
/// 코드 검증과 한 Firestore 트랜잭션으로 묶여야 하는 쓰기라서, 애초에
/// 쪼갤 수 없는 단위로 여기 두었다.
///
/// **멤버 문서에 `code` 필드가 영구히 남는다.** `firestore.rules`의
/// `inviteGrants`가 `request.resource.data.code`로 초대장을 찾으므로
/// 가입 쓰기 본문에 코드가 있어야 하는데, Firestore에는 "쓰기 본문에만
/// 있고 저장되지는 않는" 필드가 없다. [GroupMember] 도메인 모델에는 이
/// 필드가 없다(이 계획의 데이터 모양 표에도 없다) — `groupMemberFromData`가
/// 모르는 필드는 무시하므로 읽을 때는 그냥 사라진다.
///
/// **재시도**: [create]만 뺀다 — 시도마다 새 코드를 뽑으므로
/// `TaskRepositoryFirebase.add`와 같은 이유로 응답만 못 받은 성공을
/// 재시도하면 코드가 두 개 생긴다. [join]은 재시도해도 안전하다 —
/// 트랜잭션이 매번 멤버 문서 존재를 다시 확인하므로, 첫 시도가 이미
/// 성공한 뒤의 재시도는 "이미 멤버" 분기를 타 아무것도 다시 쓰지 않는다
/// (`TaskRepositoryFirebase.advanceOccurrence`와 같은 모양).
class InviteRepositoryFirebase implements InviteRepository {
  InviteRepositoryFirebase({required FirestoreService firestoreService})
    : _firestore = firestoreService;

  static const String _invitesCollection = 'inviteCodes';
  static const String _groupsCollection = 'groups';
  static const String _membersSubcollection = 'members';

  final FirestoreService _firestore;
  final Logger _log = Logger('InviteRepositoryFirebase');

  CollectionReference<Map<String, dynamic>> get _invitesRef =>
      _firestore.collection(_invitesCollection);

  DocumentReference<Map<String, dynamic>> _memberRef(
    String groupId,
    String uid,
  ) => _firestore
      .collection(_groupsCollection)
      .doc(groupId)
      .collection(_membersSubcollection)
      .doc(uid);

  @override
  /// `TaskRepositoryFirebase.add`와 같은 이유로 재시도하지 않는다 —
  /// 클래스 dartdoc 참고.
  Future<Result<InviteCode>> create({
    required String groupId,
    required String createdBy,
    required GroupRole role,
    Duration validFor = const Duration(days: 7),
    int maxUses = 1,
  }) async {
    try {
      // 충돌은 사실상 없다(29^8 ≈ 5000억 조합)지만, 코드는 Firestore가
      // 발급하는 id가 아니라 우리가 직접 고르므로 겹치면 다른 그룹의
      // 활성 초대장을 덮어쓸 수 있다. 쓰기 전에 존재를 확인하는 것이 그
      // 방지책이다 — `add()`가 전역 유일 id로 당연히 얻는 보장을
      // 직접 골라 쓰는 대가로 잃지 않기 위해서다.
      for (var attempt = 0; attempt < 5; attempt++) {
        final code = generateInviteCode();
        final ref = _invitesRef.doc(code);
        final existing = await ref.get();
        if (existing.exists) continue;

        final now = DateTime.now();
        final invite = InviteCode(
          code: code,
          groupId: groupId,
          role: role,
          createdBy: createdBy,
          expiresAt: now.add(validFor),
          maxUses: maxUses,
          useCount: 0,
          revoked: false,
        );
        await ref.set(invite.toFirestore());
        return Result.ok(invite);
      }
      return Result.error(Exception('초대 코드 생성이 다섯 번 모두 충돌했다 — 있을 수 없는 일'));
    } on Exception catch (e, s) {
      _log.warning('create failed for group $groupId', e, s);
      return Result.error(firebaseAppError(e, s));
    }
  }

  @override
  Future<Result<InviteCode?>> getByCode(String code) => withRetry(() async {
    try {
      final doc = await _invitesRef.doc(code).get();
      if (!doc.exists) return const Result.ok(null);
      return Result.ok(inviteCodeFromFirestore(doc));
    } on Exception catch (e, s) {
      _log.warning('getByCode failed for $code', e, s);
      return Result.error(firebaseAppError(e, s));
    }
  });

  @override
  Future<Result<void>> revoke(String code) => withRetry(() async {
    try {
      await _invitesRef.doc(code).update({'revoked': true});
      return const Result.ok(null);
    } on Exception catch (e, s) {
      _log.warning('revoke failed for $code', e, s);
      return Result.error(firebaseAppError(e, s));
    }
  });

  @override
  Future<Result<String>> join({required String code, required String uid}) =>
      withRetry(() async {
        try {
          final groupId = await _firestore.runTransaction((tx) async {
            final inviteRef = _invitesRef.doc(code);
            final inviteSnap = await tx.get(inviteRef);
            if (!inviteSnap.exists) {
              throw const InviteCodeNotFoundException();
            }
            final invite = inviteCodeFromData(code, inviteSnap.data()!);

            final memberRef = _memberRef(invite.groupId, uid);
            final memberSnap = await tx.get(memberRef);
            if (memberSnap.exists) {
              // 멱등: 이미 멤버다. `InviteRepository.join`의 계약 그대로
              // 성공시키되 useCount는 올리지 않는다 — 여기서 리턴하므로
              // 아래 두 쓰기 다 일어나지 않는다.
              return invite.groupId;
            }

            final now = DateTime.now();
            if (invite.revoked ||
                invite.useCount >= invite.maxUses ||
                !invite.expiresAt.isAfter(now)) {
              throw const InviteCodeInvalidException();
            }

            final member = GroupMember(
              uid: uid,
              groupId: invite.groupId,
              role: invite.role,
              joinedAt: now,
            );
            // 'code' 필드는 클래스 dartdoc 참고 — 규칙의 inviteGrants가
            // 읽어야 하므로 모델 밖에서 더한다.
            tx.set(memberRef, {...member.toFirestore(), 'code': code});
            // `useCount: invite.useCount + 1`로 직접 계산한다.
            // `FieldValue.increment`를 쓰지 않는 이유는 규칙의
            // `request.resource.data.useCount == resource.data.useCount + 1`이
            // **쓰여질 값**을 보기 때문이다 — sentinel이 아니라 평범한
            // 숫자를 보내야 트랜잭션 재시도 때마다 다시 읽은 값을 기준으로
            // 정확히 1만 올라간다는 것이 이 자리에서 눈에 보인다.
            tx.update(inviteRef, {'useCount': invite.useCount + 1});
            return invite.groupId;
          });
          return Result.ok(groupId);
        } on InviteCodeNotFoundException catch (e) {
          return Result.error(e);
        } on InviteCodeInvalidException catch (e) {
          return Result.error(e);
        } on Exception catch (e, s) {
          _log.warning('join failed for code $code', e, s);
          return Result.error(firebaseAppError(e, s));
        }
      });
}
