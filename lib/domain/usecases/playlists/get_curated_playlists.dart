import 'package:dartz/dartz.dart';
import 'package:mnect/core/usecase/usecase.dart';
import 'package:mnect/domain/repository/playlists/playlists.dart';
import 'package:mnect/service_locator.dart';

class GetCuratedPlaylistsUsecase implements UseCase<Either, dynamic> {
  @override
  Future<Either> call({params}) async {
    return await sl<PlaylistsRepository>().getCuratedPlaylists();
  }
}
