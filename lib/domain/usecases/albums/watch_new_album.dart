import 'package:dartz/dartz.dart';
import 'package:mnect/domain/repository/albums/albums.dart';

class WatchNewsAlbumsUsecase {
  final AlbumsRepository _repo;

  WatchNewsAlbumsUsecase(this._repo);

  Stream<Either> call() {
    return _repo.watchNewsAlbums();
  }
}
