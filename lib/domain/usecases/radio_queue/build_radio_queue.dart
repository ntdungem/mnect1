import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/domain/repository/radio_queue/radio_queue.dart';

class BuildRadioQueueUseCase {
  final RadioQueueRepository repository;

  BuildRadioQueueUseCase(this.repository);

  Future<List<SongEntity>> call(
    SongEntity seed, {
    int limit = 30,
  }) {
    return repository.buildRadioQueue(seed, limit: limit);
  }
}
