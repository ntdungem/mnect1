import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/data/sources/playlists/playlists_firebase_service.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';
import 'package:mnect/service_locator.dart';

class AuthSessionScope extends StatefulWidget {
  final Widget child;
  const AuthSessionScope({super.key, required this.child});

  @override
  State<AuthSessionScope> createState() => _AuthSessionScopeState();
}

class _AuthSessionScopeState extends State<AuthSessionScope> {
  StreamSubscription<User?>? _sub;
  SongPlayerCubit? _cubit;
  bool _didInitSession = false;


  @override
  void initState() {
    super.initState();

    _sub = FirebaseAuth.instance.authStateChanges().listen((user) async {
      if (!mounted) return;

      if (user == null) {
        // ✅ logout -> tắt hết
        final old = _cubit;
        _cubit = null;
        _didInitSession = false;
        if (old != null) {
          // nếu bạn có stopAndReset thì gọi, không thì old.stop()
          try {
            await old.stop();
          } catch (_) {}
          await old.close();
        }
        setState(() {});
      } else {
        // ✅ login -> tạo 1 cubit cho “phiên”
        if (_cubit == null) {
          _cubit =
              sl<SongPlayerCubit>(); // factory OK vì chỉ gọi đúng 1 lần/phiên
          setState(() {});
          if (!_didInitSession) {
            _didInitSession = true;
            await sl<PlaylistsFirebaseService>()
                .refreshTodayTopHitIfNeeded(limit: 30);
          }

        }
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    final c = _cubit;
    _cubit = null;
    c?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _cubit;
    if (c == null) return widget.child;

    // ✅ dùng .value để không bị recreate mỗi lần build
    return BlocProvider.value(
      value: c,
      child: widget.child,
    );
  }
}
