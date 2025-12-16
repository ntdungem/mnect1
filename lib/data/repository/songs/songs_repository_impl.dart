import 'package:dartz/dartz.dart';
import 'package:mnect/data/sources/songs/songs_firebase_service.dart';
import 'package:mnect/domain/repository/songs/songs.dart';
import 'package:mnect/service_locator.dart';

class SongsRepositoryImpl extends SongsRepository {
  @override
  Future<Either> getNewSongs() async {
    return await sl<SongsFirebaseService>().getNewSongs();
  }
  
  @override
  Future<Either> AddOrRemoveFavoriteSongs() {
    // TODO: implement AddOrRemoveFavoriteSongs
    throw UnimplementedError();
  }
  
  @override
  Future<Either> getArtistTopSongs(String artistId) {
    return sl<SongsFirebaseService>().getArtistTopSongs(artistId);
  }

}
