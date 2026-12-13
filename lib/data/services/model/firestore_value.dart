import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore에서 읽은 값을 날짜로 바꾼다. 날짜가 아니면 null이다.
///
/// **던지지 않는 것이 이 함수의 존재 이유다.** `as Timestamp?`를 그냥 쓰면
/// 값이 null이 아니면서 Timestamp도 아닐 때 CastError가 난다. 파싱 함수들은
/// 스냅샷 스트림이 문서마다 도는 자리에서 불리므로, 깨진 문서 하나가 예외를
/// 던지면 그 화면 전체가 날아간다. 잘못된 날짜는 "값이 없다"로 보는 편이
/// 언제나 낫다.
///
/// `DateTime`도 받는 이유는 테스트다 — `fake_cloud_firestore`와 손으로 만든
/// Map은 `DateTime`을 그대로 담는다.
DateTime? firestoreDate(Object? value) => switch (value) {
      Timestamp() => value.toDate(),
      DateTime() => value,
      _ => null,
    };
