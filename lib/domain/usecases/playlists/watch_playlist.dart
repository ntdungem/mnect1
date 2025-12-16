import 'package:dartz/dartz.dart';
import 'package:mnect/domain/entities/playlists/playlists.dart';
import 'package:mnect/domain/repository/playlists/playlists.dart';

class WatchUserPlaylistsUsecase {
  final PlaylistsRepository _repo;

  WatchUserPlaylistsUsecase(this._repo);

  /// Stream<Either<Failure, List<PlaylistEntity>>>
  Stream<Either> call() {
    return _repo.watchUserPlaylists();
  }
}
