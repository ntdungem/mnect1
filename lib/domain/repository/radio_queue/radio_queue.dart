import 'package:mnect/domain/entities/song/song.dart';

abstract class RadioQueueRepository {
  /// Tạo danh sách bài hát "radio" dựa trên 1 bài seed.
  /// [limit] là số bài tối đa (bao gồm cả seed).
  Future<List<SongEntity>> buildRadioQueue(
    SongEntity seed, {
    int limit = 30,
  });
}
