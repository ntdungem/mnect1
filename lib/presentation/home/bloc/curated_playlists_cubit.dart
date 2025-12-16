import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/domain/usecases/playlists/get_curated_playlists.dart';
import 'package:mnect/presentation/home/bloc/curated_playlists_state.dart';
import 'package:mnect/service_locator.dart';

class CuratedPlaylistsCubit extends Cubit<CuratedPlaylistsState> {
  CuratedPlaylistsCubit() : super(CuratedPlaylistsLoading());

  Future<void> getCuratedPlaylists() async {
    final result = await sl<GetCuratedPlaylistsUsecase>().call();

    result.fold(
      (l) => emit(CuratedPlaylistsFailure()),
      (data) {
        final playlists = data as List; // List<PlaylistEntity>
        emit(CuratedPlaylistsLoaded(playlists: playlists.cast()));
      },
    );
  }
}
