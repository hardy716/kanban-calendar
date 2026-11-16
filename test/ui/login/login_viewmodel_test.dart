// 로그인 화면의 ViewModel. 공식 아키텍처로 넘어온 **마지막** 화면이다.
//
// 대역은 test/data/repositories/auth_repository_test.dart의 공개
// [FakeAuthRepository]를 그대로 가져다 쓴다 — 그 파일이 Repository 계약을
// 따로 검증하고 있으므로, 여기서 또 가짜를 만들면 "대역만 통과하는
// ViewModel"이 생긴다.
//
// 이 파일이 지키려는 성질은 하나로 요약된다: **도메인 결과와 인프라 실패는
// 다른 것이다.** 비밀번호 오타(`InvalidCredentials`)와 네트워크 장애를 둘 다
// `error`로 뭉개면 화면이 "다시 시도해 주세요"밖에 말할 수 없다.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_board/domain/models/auth/auth_outcome.dart';
import 'package:kanban_board/ui/login/view_models/login_viewmodel.dart';
import 'package:kanban_board/utils/result.dart';

import '../../data/repositories/auth_repository_test.dart'
    show FakeAuthRepository;

/// `signIn`을 열어 둔 채로 붙잡는 [FakeAuthRepository].
///
/// 재진입 방지는 "실행 중"이라는 창이 실제로 열려 있어야만 관찰할 수 있다 —
/// 대역이 즉시 끝나면 두 번째 execute는 이미 끝난 명령을 다시 실행하는
/// 것이라 Command의 가드를 전혀 밟지 않는다.
class _GatedAuthRepository extends FakeAuthRepository {
  final Completer<void> gate = Completer<void>();
  int signInCalls = 0;

  @override
  Future<Result<SignInOutcome>> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    await gate.future;
    return super.signIn(email: email, password: password);
  }
}

void main() {
  late FakeAuthRepository repository;
  late LoginViewModel viewModel;

  const credentials = CredentialsArgs(
    email: 'ok@example.com',
    password: 'pw',
  );

  setUp(() {
    repository = FakeAuthRepository();
    viewModel = LoginViewModel(authRepository: repository);
  });

  group('signIn', () {
    test('성공하면 completed가 되고 결과를 드러낸다', () async {
      repository.seedAccount(email: 'ok@example.com', password: 'pw');

      await viewModel.signIn.execute(credentials);

      expect(viewModel.signIn.completed, isTrue);
      expect(viewModel.signIn.error, isFalse);
      expect(viewModel.signIn.running, isFalse);
      expect(viewModel.signInOutcome, isA<SignedIn>());
    });

    // 이 레포가 가장 지키고 싶은 구분이다. 자격 오류는 "서버와 통신이 됐고
    // 답을 받았다"는 뜻이라 **성공**이다. error로 만들면 비밀번호 오타가
    // 네트워크 장애와 구분되지 않는다.
    test('자격이 틀린 것은 error가 아니라 결과다', () async {
      repository.seedAccount(email: 'ok@example.com', password: 'pw');

      await viewModel.signIn.execute(
        const CredentialsArgs(email: 'ok@example.com', password: 'wrong'),
      );

      expect(viewModel.signIn.completed, isTrue);
      expect(viewModel.signIn.error, isFalse);
      expect(viewModel.signInOutcome, isA<InvalidCredentials>());
    });

    test('진짜 실패는 error이고, execute는 던지지 않는다', () async {
      repository.seedAccount(email: 'ok@example.com', password: 'pw');
      repository.nextFailure = Exception('network down');

      // Command.execute가 던지지 않는 것이 계약이다 — 화면이 try/catch 없이
      // await하기 때문에, 여기서 새면 아무도 잡지 않는 Future 위에서 터진다.
      await expectLater(viewModel.signIn.execute(credentials), completes);

      expect(viewModel.signIn.error, isTrue);
      expect(viewModel.signIn.completed, isFalse);
      expect(viewModel.signIn.result, isA<Error<void>>());
    });

    test('실패는 앞선 결과를 지운다 — 배너가 옛 문구로 남으면 안 된다', () async {
      repository.seedAccount(email: 'ok@example.com', password: 'pw');
      await viewModel.signIn.execute(
        const CredentialsArgs(email: 'ok@example.com', password: 'wrong'),
      );
      expect(viewModel.signInOutcome, isA<InvalidCredentials>());

      repository.nextFailure = Exception('network down');
      await viewModel.signIn.execute(credentials);

      expect(viewModel.signIn.error, isTrue);
      expect(viewModel.signInOutcome, isNull,
          reason: '네트워크 장애인데 "Invalid email or password"가 남아 있으면 '
              '사용자는 맞는 비밀번호를 계속 다시 친다');
    });

    test('미인증 계정은 NeedsEmailVerification을 드러낸다', () async {
      repository.seedAccount(
        email: 'pending@example.com',
        password: 'pw',
        verified: false,
      );

      await viewModel.signIn.execute(
        const CredentialsArgs(email: 'pending@example.com', password: 'pw'),
      );

      expect(viewModel.signIn.completed, isTrue);
      expect(viewModel.signIn.error, isFalse);
      expect(viewModel.signInOutcome, isA<NeedsEmailVerification>());
      expect(repository.needsEmailVerification, isTrue);
    });

    test('실행 중 두 번째 execute는 동작을 한 번만 돌린다', () async {
      final gated = _GatedAuthRepository()
        ..seedAccount(email: 'ok@example.com', password: 'pw');
      final model = LoginViewModel(authRepository: gated);

      final first = model.signIn.execute(credentials);
      expect(model.signIn.running, isTrue);

      await model.signIn.execute(credentials); // 무시되어야 한다
      expect(gated.signInCalls, 1);

      gated.gate.complete();
      await first;

      expect(gated.signInCalls, 1);
      expect(model.signIn.running, isFalse);
      expect(model.signInOutcome, isA<SignedIn>());
    });
  });

  group('signUp', () {
    test('가입 성공은 SignedUp을 드러낸다', () async {
      await viewModel.signUp.execute(
        const CredentialsArgs(email: 'new@example.com', password: 'pw1234'),
      );

      expect(viewModel.signUp.completed, isTrue);
      expect(viewModel.signUp.error, isFalse);
      expect(viewModel.signUpOutcome, isA<SignedUp>());
    });

    // signIn과 같은 규칙 — 폼에서 바로잡을 수 있는 입력 문제는 오류가 아니다.
    test('이미 쓰는 이메일은 error가 아니라 결과다', () async {
      repository.seedAccount(email: 'taken@example.com', password: 'pw');

      await viewModel.signUp.execute(
        const CredentialsArgs(email: 'taken@example.com', password: 'pw1234'),
      );

      expect(viewModel.signUp.completed, isTrue);
      expect(viewModel.signUp.error, isFalse);
      expect(viewModel.signUpOutcome, isA<EmailAlreadyInUse>());
    });

    test('진짜 실패는 error다', () async {
      repository.nextFailure = Exception('network down');

      await expectLater(
        viewModel.signUp.execute(
          const CredentialsArgs(email: 'new@example.com', password: 'pw1234'),
        ),
        completes,
      );

      expect(viewModel.signUp.error, isTrue);
      expect(viewModel.signUpOutcome, isNull);
    });
  });

  group('checkEmailVerified', () {
    setUp(() {
      repository.seedAccount(
        email: 'pending@example.com',
        password: 'pw',
        verified: false,
      );
    });

    // 과거에 `Ok(false)`를 "성공했으니 넘어가자"로 읽어, 아직 인증하지 않은
    // 사용자를 빈 보드 목록에 떨어뜨린 버그가 있었다. 명령이 completed인 것과
    // **인증이 됐다**는 것은 다른 사실이다 — 화면은 [verified]를 봐야 한다.
    test('Ok(false)는 넘어갈 신호가 아니다 — verified는 false로 남는다', () async {
      await viewModel.signIn.execute(
        const CredentialsArgs(email: 'pending@example.com', password: 'pw'),
      );

      await viewModel.checkEmailVerified.execute();

      expect(viewModel.checkEmailVerified.error, isFalse,
          reason: '"아직 아니다"는 실패가 아니다');
      expect(viewModel.verified, isFalse);
    });

    test('서버에서 인증을 마치면 verified가 true가 된다', () async {
      await viewModel.signIn.execute(
        const CredentialsArgs(email: 'pending@example.com', password: 'pw'),
      );
      repository.verifyEmailOnServer('pending@example.com');

      await viewModel.checkEmailVerified.execute();

      expect(viewModel.checkEmailVerified.completed, isTrue);
      expect(viewModel.verified, isTrue);
    });

    test('확인 자체가 실패하면 error이고 verified는 false다', () async {
      await viewModel.signIn.execute(
        const CredentialsArgs(email: 'pending@example.com', password: 'pw'),
      );
      repository.verifyEmailOnServer('pending@example.com');
      repository.nextFailure = Exception('network down');

      await expectLater(viewModel.checkEmailVerified.execute(), completes);

      expect(viewModel.checkEmailVerified.error, isTrue);
      expect(viewModel.verified, isFalse);
    });
  });

  group('sendVerificationEmail', () {
    test('성공하면 completed다', () async {
      repository.seedAccount(
        email: 'pending@example.com',
        password: 'pw',
        verified: false,
      );
      await viewModel.signIn.execute(
        const CredentialsArgs(email: 'pending@example.com', password: 'pw'),
      );
      final before = repository.sendVerificationEmailCalls;

      await viewModel.sendVerificationEmail.execute();

      expect(viewModel.sendVerificationEmail.completed, isTrue);
      expect(repository.sendVerificationEmailCalls, before + 1);
    });

    test('실패하면 error다', () async {
      repository.seedAccount(
        email: 'pending@example.com',
        password: 'pw',
        verified: false,
      );
      await viewModel.signIn.execute(
        const CredentialsArgs(email: 'pending@example.com', password: 'pw'),
      );
      repository.nextFailure = Exception('too many requests');

      await expectLater(viewModel.sendVerificationEmail.execute(), completes);

      expect(viewModel.sendVerificationEmail.error, isTrue);
      expect(viewModel.sendVerificationEmail.completed, isFalse);
    });
  });

  group('sendPasswordReset', () {
    test('성공하면 completed다', () async {
      await viewModel.sendPasswordReset.execute('ok@example.com');

      expect(viewModel.sendPasswordReset.completed, isTrue);
      expect(viewModel.sendPasswordReset.error, isFalse);
      expect(repository.passwordResetCalls, 1);
    });

    test('실패하면 error다', () async {
      repository.nextFailure = Exception('network down');

      await expectLater(
        viewModel.sendPasswordReset.execute('ok@example.com'),
        completes,
      );

      expect(viewModel.sendPasswordReset.error, isTrue);
      expect(viewModel.sendPasswordReset.completed, isFalse);
    });
  });
}
