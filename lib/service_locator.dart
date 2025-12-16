import 'package:audio_session/audio_session.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get_it/get_it.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mnect/data/repository/albums/albums_repository_impl.dart';
import 'package:mnect/data/repository/auth/auth_repository_impl.dart';
import 'package:mnect/data/repository/playlists/playlists_repository_impl.dart';
import 'package:mnect/data/repository/radio_queue/radio_queue_impl.dart';
import 'package:mnect/data/repository/search/search_repository_impl.dart';
import 'package:mnect/data/repository/songs/songs_repository_impl.dart';
import 'package:mnect/data/sources/albums/albums_firebase_service.dart';
import 'package:mnect/data/sources/albums/albums_update_request_firebase_service.dart';
import 'package:mnect/data/sources/artist/artist_update_request_firebase_service.dart';
import 'package:mnect/data/sources/auth/auth_firebase_service.dart';
import 'package:mnect/data/sources/playlists/playlists_firebase_service.dart';
import 'package:mnect/data/sources/songs/song_update_request_firebase_service.dart';
import 'package:mnect/data/sources/songs/songs_firebase_service.dart';
import 'package:mnect/domain/repository/albums/albums.dart';
import 'package:mnect/domain/repository/auth/auth.dart';
import 'package:mnect/domain/repository/playlists/playlists.dart';
import 'package:mnect/domain/repository/radio_queue/radio_queue.dart';
import 'package:mnect/domain/repository/search/search.dart';
import 'package:mnect/domain/repository/songs/songs.dart';
import 'package:mnect/domain/usecases/albums/get_album_songs.dart';
import 'package:mnect/domain/usecases/albums/get_news_albums.dart';
import 'package:mnect/domain/usecases/albums/watch_new_album.dart';
import 'package:mnect/domain/usecases/auth/signin.dart';
import 'package:mnect/domain/usecases/auth/signup.dart';
import 'package:mnect/domain/usecases/playlists/get_curated_playlists.dart';
import 'package:mnect/domain/usecases/playlists/get_playlist_songs.dart';
import 'package:mnect/domain/usecases/playlists/get_user_playlist.dart';
import 'package:mnect/domain/usecases/playlists/watch_playlist.dart';
import 'package:mnect/domain/usecases/radio_queue/build_radio_queue.dart';
import 'package:mnect/domain/usecases/search/search_all_usecase.dart';
import 'package:mnect/domain/usecases/songs/get_new_songs.dart';
import 'package:mnect/presentation/search/bloc/search_cubit.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';

final sl = GetIt.instance;

Future<void> initilizeDependecies() async {
  sl.registerSingleton<AuthFirebaseService>(AuthFirebaseServiceImpl());
  sl.registerSingleton<SongsFirebaseService>(SongsFirebaseServiceImpl());
  sl.registerSingleton<PlaylistsFirebaseService>(
      PlaylistsFirebaseServiceImpl());
  sl.registerSingleton<AlbumsFirebaseService>(AlbumsFirebaseServiceImpl());

  sl.registerSingleton<AuthRepository>(AuthRepositoryImpl());
  sl.registerSingleton<SongsRepository>(SongsRepositoryImpl());
  sl.registerSingleton<PlaylistsRepository>(PlaylistsRepositoryImpl());
  sl.registerSingleton<AlbumsRepository>(AlbumsRepositoryImpl());
  sl.registerLazySingleton<SearchRepository>(
      () => SearchRepositoryImpl(FirebaseFirestore.instance));
  sl.registerLazySingleton<RadioQueueRepository>(
    () => RadioQueueRepositoryImpl(FirebaseFirestore.instance),
  );

  sl.registerSingleton<SignupUsecase>(SignupUsecase());
  sl.registerSingleton<SigninUsecase>(SigninUsecase());
  sl.registerSingleton<GetNewSongsUsecase>(GetNewSongsUsecase());
  sl.registerSingleton<GetUserPlaylistsUsecase>(GetUserPlaylistsUsecase());
  sl.registerSingleton<GetCuratedPlaylistsUsecase>(
      GetCuratedPlaylistsUsecase()); // 👈 THÊM
  sl.registerSingleton<GetPlaylistSongsUsecase>(
    GetPlaylistSongsUsecase(sl<PlaylistsRepository>()),
  );
  sl.registerSingleton<GetNewsAlbumsUsecase>(GetNewsAlbumsUsecase());
  sl.registerSingleton<GetAlbumSongsUsecase>(
    GetAlbumSongsUsecase(sl<AlbumsRepository>()),
  );
  sl.registerLazySingleton(() => SearchAllUseCase(sl<SearchRepository>()));
  sl.registerFactory(() => SearchCubit(sl<SearchAllUseCase>()));
  // sl.registerLazySingleton<AudioPlayer>(() => AudioPlayer());
  sl.registerLazySingleton(
    () => BuildRadioQueueUseCase(sl<RadioQueueRepository>()),
  );

  // SongPlayerCubit – dùng usecase ở trên
  // sl.registerLazySingleton(
  //   () => SongPlayerCubit(
  //     sl<BuildRadioQueueUseCase>(),
  //   ),
  // );
  sl.registerFactory(
    () => SongPlayerCubit(
      sl<BuildRadioQueueUseCase>(),
      sl<AudioPlayer>(),
    ),
  );
  sl.registerLazySingleton<AudioPlayer>(() {
    final player = AudioPlayer();

    // Cấu hình audio session – chạy nền, tôn trọng audio focus
    AudioSession.instance.then((session) async {
      await session.configure(const AudioSessionConfiguration.music());
    });

    return player;
  });
  // sl.registerFactory(()=> SongPlayerCubit(sl<BuildRadioQueueUseCase>()));
  sl.registerLazySingleton<WatchUserPlaylistsUsecase>(
    () => WatchUserPlaylistsUsecase(sl<PlaylistsRepository>()),
  );
  sl.registerLazySingleton<WatchNewsAlbumsUsecase>(
    () => WatchNewsAlbumsUsecase(sl()),
  );
  sl.registerLazySingleton<ArtistUpdateRequestFirebaseService>(
    () => ArtistUpdateRequestFirebaseServiceImpl(),
  );

  sl.registerLazySingleton<SongUpdateRequestFirebaseService>(
    () => SongUpdateRequestFirebaseService(),
  );

  sl.registerLazySingleton<AlbumUpdateRequestFirebaseService>(
    () => AlbumUpdateRequestFirebaseService(),
  );
}
