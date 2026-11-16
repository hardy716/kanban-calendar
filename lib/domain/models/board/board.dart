import 'package:freezed_annotation/freezed_annotation.dart';

part 'board.freezed.dart';

@freezed
sealed class Board with _$Board {
  const factory Board({
    required String id,
    required String name,
    required String ownerId,
    required DateTime createdAt,
    DateTime? updatedAt,
    int? colorValue,
  }) = _Board;
}
