import 'package:dartz/dartz.dart';
import 'package:mnect/domain/repository/playlists/playlists.dart';

class GetPlaylistSongsUsecase {
  final PlaylistsRepository repository;

  GetPlaylistSongsUsecase(this.repository);

  Future<Either> call(String playlistId) {
    return repository.getPlaylistSongs(playlistId);
  }
}
