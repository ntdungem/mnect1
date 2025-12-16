import 'package:dartz/dartz.dart';

abstract class AlbumsRepository {
  Future<Either> getNewsAlbums();
  Future<Either> getAlbumSongs(String albumId);
  Future<Either> getArtistAlbums(String artistId, {int limit = 3});
  Stream<Either> watchNewsAlbums();

}
