import 'dart:async';
import 'package:flutter/material.dart';
import 'package:mnect/presentation/choose_mode/pages/choose_mode.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mnect/presentation/splash/pages/splash.dart';
import 'package:mnect/presentation/intro/pages/get_started.dart';
import 'package:mnect/presentation/auth/pages/auth_gate.dart';

class AppBootstrapper extends StatefulWidget {
  const AppBootstrapper({super.key});

  @override
  State<AppBootstrapper> createState() => _AppBootstrapperState();
}

class _AppBootstrapperState extends State<AppBootstrapper> {
  bool _doneSplash = false;
  bool _hasSeenGetStarted = false;
  bool _hasChosenMode = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    // 1) Always splash first
    await Future.delayed(const Duration(seconds: 2));

    // 2) Read local flags
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getBool('hasSeenGetStarted') ?? false;
    final chosen = prefs.getBool('hasChosenMode') ?? false;

    if (!mounted) return;
    setState(() {
      _doneSplash = true;
      _hasSeenGetStarted = seen;
      _hasChosenMode = chosen;
    });
  }

  Future<void> _markSeenGetStarted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hasSeenGetStarted', true);
    if (!mounted) return;
    setState(() => _hasSeenGetStarted = true);
  }

  Future<void> _markChosenMode() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hasChosenMode', true);
    if (!mounted) return;
    setState(() => _hasChosenMode = true);
  }

  @override
  Widget build(BuildContext context) {
    // Splash always first
    if (!_doneSplash) return const SplashPage();

    // Intro flow (only first time / when not completed)
    if (!_hasSeenGetStarted) {
      return GetStartedPage(
        onFinished: () async => _markSeenGetStarted(),
      );
    }

    if (!_hasChosenMode) {
      return ChooseModePage(
        onFinished: () async => _markChosenMode(),
      );
    }

    // Finally: auth gate (login -> main, logout -> auth)
    return const AuthGate();
  }
}
