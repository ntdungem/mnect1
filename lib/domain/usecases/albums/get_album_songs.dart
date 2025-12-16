import 'package:dartz/dartz.dart';
import 'package:mnect/domain/repository/albums/albums.dart';

class GetAlbumSongsUsecase {
  final AlbumsRepository repository;

  GetAlbumSongsUsecase(this.repository);

  Future<Either> call(String albumId) {
    return repository.getAlbumSongs(albumId);
  }
}
