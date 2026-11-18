import 'package:flutter/foundation.dart';

import '../../../domain/models/auth/auth_outcome.dart';
import '../../../utils/result.dart';

/// 인증 상태의 단일 진실.
///
/// `ChangeNotifier`인 이유는 `go_router`의 `refreshListenable`에 그대로
/// 꽂기 위해서다 — 로그아웃되면 라우터가 알아서 /login으로 보낸다.
/// 공식 가이드가 "Repository가 앱 전역 생명주기 상태를 소유한다"고 말하는
/// 바로 그 자리다.
abstract class AuthRepository extends ChangeNotifier {
  /// 로그인했고 이메일까지 인증된 상태면 true.
  bool get isAuthenticated;

  /// 로그인한 사용자의 uid. 없으면 null.
  String? get userId;

  /// 로그인한 사용자의 이메일. 없으면 null.
  ///
  /// [userId]와 달리 인증 여부로 막지 않는다. uid는 Firestore의 소유자
  /// 필터로 들어가므로 인증된 세션에서만 유효해야 하지만, 이메일은 화면에
  /// 보여주는 값이다 — 인증 대기 화면이 "이 주소로 메일을 보냈다"고 말할 수
  /// 있어야 한다.
  String? get email;

  /// 로그인은 했지만 이메일을 인증하지 않은 상태면 true.
  ///
  /// [isAuthenticated]와 나누는 이유는 사용자가 할 일이 다르기 때문이다 —
  /// 이쪽은 메일함을 열면 되고, 저쪽은 다시 로그인해야 한다. 합치면
  /// 미인증 사용자가 "세션이 만료됐다"는 엉뚱한 안내를 받는다.
  bool get needsEmailVerification;

  /// 이 저장소가 **진짜 계정을 들고 있는가.**
  ///
  /// 상태가 아니라 **능력**이다. 지금 사용자가 무엇을 했는지와 무관하게
  /// 구현마다 고정이다 — Firebase는 true, 메모리 데모는 false.
  ///
  /// true일 때만 뜻이 있는 것들: 다른 계정으로 로그인(계정이 여럿이어야
  /// 한다), 비밀번호 변경(저장된 자격이 있어야 한다), 계정 탈퇴(지울 계정
  /// 레코드가 있어야 한다). 화면은 이 답을 보고 그 메뉴를 낼지 정한다.
  ///
  /// 로그인·로그아웃은 이 값과 무관하게 **언제나 동작한다.** 그 둘은 세션을
  /// 켜고 끄는 일이라 계정 저장소가 없어도 말이 된다. 데모가 그래서
  /// 로그인 화면까지 그대로 보여줄 수 있다.
  ///
  /// **위젯에 `if (데모)`를 넣지 않으려고 여기 둔다.** 데모 동작은 구현을
  /// 갈아 끼우는 것으로 끝나야 하고, 그 규칙이 깨지면 방문자가 보는 앱과
  /// 실제 앱이 달라지면서 그 분기가 운영 코드에 남는다. 화면은 "데모인가"를
  /// 묻지 않고 "계정을 들고 있는가"를 묻는다.
  bool get supportsAccountManagement;

  Future<Result<SignInOutcome>> signIn({
    required String email,
    required String password,
  });

  Future<Result<SignUpOutcome>> signUp({
    required String email,
    required String password,
  });

  Future<Result<void>> sendVerificationEmail();

  /// 서버에서 인증 상태를 다시 읽는다. 인증됐으면 true.
  Future<Result<bool>> checkEmailVerified();

  Future<Result<void>> sendPasswordResetEmail(String email);

  /// 비밀번호를 다시 확인한다. 맞으면 true.
  ///
  /// 틀린 비밀번호는 `Result.error`가 아니라 `Ok(false)`다 —
  /// [checkEmailVerified]와 같은 모양이고 같은 이유다: 서버와 통신이 됐고
  /// 답을 받았으므로 실패가 아니다. 섞으면 오타와 네트워크 장애가 같은
  /// 문구를 받는다.
  ///
  /// 되돌릴 수 없는 동작([deleteAccount]) 앞에 선다. Firebase가 `delete()`에
  /// 최근 로그인을 요구하기도 하지만(`requires-recent-login`), 더 큰 이유는
  /// 로그인한 채 자리를 비운 사이 남이 계정을 지우는 것을 막는 것이다.
  Future<Result<bool>> reauthenticate({required String password});

  /// 비밀번호를 바꾼다.
  ///
  /// [currentPassword]를 **정책으로 검사하지 않는다.** 그것은 이미 존재하는
  /// 비밀번호이고, 정책은 그것이 만들어진 뒤에 생겼을 수 있다. 검사하면
  /// 서버에서는 멀쩡한 비밀번호를 쓰는 사람이 바꾸지도 못하고 갇힌다 —
  /// 정책을 도입한 바로 그 사람들이 먼저 막힌다.
  ///
  /// 틀린 현재 비밀번호는 `Result.error`가 아니라
  /// `Ok(WrongCurrentPassword())`다. 로그인의 `InvalidCredentials`와 같은
  /// 이유다 — 서버와 통신이 됐고 답을 받았다.
  Future<Result<ChangePasswordOutcome>> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// 계정과 사용자 문서(`users/{uid}`)를 지운다. 되돌릴 수 없다.
  ///
  /// **앱 데이터(보드·태스크)는 지우지 않는다.** 그건 다른 Repository의
  /// 것이고, 공식 가이드의 "Repositories should never be aware of each
  /// other"가 여기서도 그대로 적용된다. 둘을 엮고 **순서를 정하는** 자리는
  /// 호출부다 — `DeleteAccountViewModel`의 머리말 참고.
  Future<Result<void>> deleteAccount();

  Future<Result<void>> signOut();
}
