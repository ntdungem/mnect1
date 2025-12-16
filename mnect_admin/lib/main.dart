import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mnect_admin/presentation/pages/album/album_page.dart';
import 'package:mnect_admin/presentation/pages/album/album_update_request.dart';
import 'package:mnect_admin/presentation/pages/artists/artists_requests_page.dart';
import 'package:mnect_admin/presentation/pages/songs/song_page.dart';
import 'package:mnect_admin/presentation/pages/songs/song_update_request_page.dart';
import 'package:mnect_admin/presentation/pages/user/user_page.dart';
import 'package:mnect_admin/presentation/pages/user/user_update_request.dart';

import 'firebase_options.dart';
import 'presentation/layout/admin_shell.dart';
import 'presentation/pages/login/login_page.dart';
import 'presentation/pages/dashboard/dashboard_page.dart';
import 'presentation/pages/artists/artists_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const MnectAdminApp());
}

class MnectAdminApp extends StatelessWidget {
  const MnectAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    final router = GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginPage(),
        ),

        // Shell cho các route admin
        ShellRoute(
          builder: (context, state, child) {
            return AdminShell(child: child);
          },
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const DashboardPage(),
            ),
            GoRoute(
              path: '/artists',
              builder: (context, state) => const ArtistsPage(),
            ),
            GoRoute(
              path: '/artist-requests',
              builder: (context, state) => const ArtistRequestsPage(),
            ),
            GoRoute(
              path: '/albums',
              builder: (context, state) => const AlbumsPage(),
            ),
            GoRoute(
              path: '/album-update-request',
              builder: (context, state) => const AlbumUpdateRequestPage(),
            ),
            GoRoute(
              path: '/songs',
              builder: (context, state) => const SongsPage(),
            ),
            GoRoute(
              path: '/song-update-request',
              builder: (context, state) => const SongUpdateRequestPage(),
              // builder: (context, state) => const SongRequestsPage(),
            ),
            GoRoute(
              path: '/users',
              builder: (context, state) => const UsersPage(),
            ),
            GoRoute(
              path: '/user-requests',
              builder: (context, state) => const UserRequestsPage(),
            ),

            // TODO: /albums, /songs, /playlists ...
          ],
        ),
      ],
    );

    return MaterialApp.router(
      title: 'Mnect Admin',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF0051),
          brightness: Brightness.dark,
        ),
      ),
    );
  }
}
