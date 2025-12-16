import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:mnect/presentation/auth/pages/signin.dart';
import 'package:mnect/presentation/choose_mode/pages/choose_mode.dart';
import 'package:mnect/presentation/splash/pages/splash.dart';
import 'package:mnect/presentation/intro/pages/get_started.dart';
import 'package:mnect/presentation/auth/pages/signup_or_signin.dart';
import 'package:mnect/presentation/main/main_navigation_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SplashThenRoute extends StatefulWidget {
  const SplashThenRoute({super.key});

  @override
  State<SplashThenRoute> createState() => _SplashThenRouteState();
}

class _SplashThenRouteState extends State<SplashThenRoute> {
  bool _ready = false;
  Widget? _next;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    // 1) show splash for a short moment (hoặc bạn dùng animation xong callback)
    await Future.delayed(const Duration(milliseconds: 900));

    // 2) read local flags
    final prefs = await SharedPreferences.getInstance();
    final hasSeenGetStarted = prefs.getBool('hasSeenGetStarted') ?? false;
    final hasChosenMode = prefs.getBool('hasChosenMode') ?? false;

    // 3) auth state (sync)
    final user = FirebaseAuth.instance.currentUser;

    Widget next;
    if (!hasSeenGetStarted) {
      next = const GetStartedPage();
    } else if (!hasChosenMode) {
      next = const ChooseModePage();
    } else if (user == null) {
      next = const SignupOrSignin(); // hoặc SignInPage
      // next = SignInPage();
    } else {
      next = const MainNavigationPage();
    }

    if (!mounted) return;
    setState(() {
      _next = next;
      _ready = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SplashPage();
    return _next!;
  }
}
