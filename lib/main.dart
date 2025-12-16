import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:mnect/core/configs/theme/app_theme.dart';
import 'package:mnect/firebase_options.dart';
import 'package:mnect/presentation/auth/pages/auth_gate.dart';
import 'package:mnect/presentation/auth/widget/auth_session_scope.dart';
import 'package:mnect/presentation/choose_mode/bloc/theme_cubit.dart';
import 'package:mnect/presentation/main/app_bootstrapper.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';
import 'package:mnect/presentation/splash/pages/splash.dart';
import 'package:mnect/presentation/splash/pages/splash_then_route.dart';
import 'package:mnect/service_locator.dart';
import 'package:path_provider/path_provider.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1) Init JustAudioBackground
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.mnect.app.channel.audio',
    androidNotificationChannelName: 'Mnect playback',
    androidNotificationOngoing: true,
  );

  final HydratedStorage storage = await HydratedStorage.build(
    storageDirectory: kIsWeb
        ? HydratedStorageDirectory.web
        : HydratedStorageDirectory(
            (await getApplicationDocumentsDirectory()).path,
          ),
  );

  HydratedBloc.storage = storage;

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  await initilizeDependecies();

  runApp(const MyApp());
}


class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => ThemeCubit()), 
          // BlocProvider(create: (_)=> sl<SongPlayerCubit>())
        ],
        child: BlocBuilder<ThemeCubit, ThemeMode>(
          builder: (context, mode) => MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: mode,
            debugShowCheckedModeBanner: false,
            // home: const SplashPage(),
            // home: const AuthGate(),
            // home: const SplashThenRoute(),
            home: const AppBootstrapper(),
            builder: (context, child) {
              if (child == null) return const SizedBox.shrink();
              return AuthSessionScope(
                  child: child); // <-- tạo widget này ở bước 2
            },
          ),
        ));
  }
}
