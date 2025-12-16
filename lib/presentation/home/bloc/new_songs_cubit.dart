import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/domain/usecases/songs/get_new_songs.dart';
import 'package:mnect/presentation/home/bloc/new_songs_state.dart';
import 'package:mnect/service_locator.dart';

class NewSongsCubit extends Cubit<NewSongsState> {
  NewSongsCubit() : super(NewSongsLoading());

  Future<void> getNewSongs() async {
    var returnedSongs = await sl<GetNewSongsUsecase>().call();

    returnedSongs.fold((l) {
      emit(NewSongLoadFailure());
    }, (data) {
      final songs = data as List;
      emit(NewSongsLoaded(songs: songs.cast()));
      // emit(NewSongsLoaded(songs: data));
    });
  }
}
