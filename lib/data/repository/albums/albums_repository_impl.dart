import 'package:dartz/dartz.dart';
import 'package:mnect/data/sources/albums/albums_firebase_service.dart';
import 'package:mnect/domain/repository/albums/albums.dart';
import 'package:mnect/service_locator.dart';

class AlbumsRepositoryImpl extends AlbumsRepository {
  @override
  Future<Either> getNewsAlbums() async {
    return await sl<AlbumsFirebaseService>().getNewsAlbums();
  }
  
  @override
  Future<Either> getAlbumSongs(String albumId) async {
    return await sl<AlbumsFirebaseService>().getAlbumSongs(albumId);

  }
  @override
  Future<Either> getArtistAlbums(String artistId, {int limit = 3}) async {
    return sl<AlbumsFirebaseService>().getArtistAlbums(artistId, limit: limit);
  }

    @override
  Stream<Either> watchNewsAlbums() {
    return sl<AlbumsFirebaseService>().watchNewsAlbums();
  }
}
