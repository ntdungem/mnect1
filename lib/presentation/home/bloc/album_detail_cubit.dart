import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/domain/usecases/albums/get_album_songs.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'album_detail_state.dart';

class AlbumDetailCubit extends Cubit<AlbumDetailState> {
  final GetAlbumSongsUsecase getAlbumSongsUsecase;

  AlbumDetailCubit(this.getAlbumSongsUsecase) : super(AlbumDetailInitial());

  Future<void> load(String albumId) async {
    emit(AlbumDetailLoading());
    final result = await getAlbumSongsUsecase(albumId);

    result.fold(
      (l) => emit(AlbumDetailError(l.toString())),
      (r) => emit(AlbumDetailLoaded(List<SongEntity>.from(r))),
    );
  }
}
