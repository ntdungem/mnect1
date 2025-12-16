// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:flutter/material.dart';
// import 'package:mnect/presentation/auth/pages/signin.dart';
// import 'package:mnect/presentation/auth/pages/signup_or_signin.dart';
// import 'package:mnect/presentation/main/main_navigation_page.dart';

// class AuthGate extends StatelessWidget {
//   const AuthGate({super.key});

//   @override
//   Widget build(BuildContext context) {
//     return StreamBuilder<User?>(
//       stream: FirebaseAuth.instance.authStateChanges(),
//       builder: (context, snap) {
//         if (snap.connectionState == ConnectionState.waiting) {
//           return const Scaffold(
//             body: Center(child: CircularProgressIndicator()),
//           );
//         }

//         final user = snap.data;

//         if (user == null) {
//           // Chưa đăng nhập -> màn Auth
//           // return const SignupOrSignin();
//           return SignInPage();
//         }

//         // Đã đăng nhập -> vào app chính
//         return const MainNavigationPage();
//       },
//     );
//   }
// }
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/presentation/auth/pages/signup_or_signin.dart';
import 'package:mnect/presentation/main/main_navigation_page.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';
import 'package:mnect/service_locator.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }

        final user = snap.data;
        if (user == null) return const SignupOrSignin();
        return const MainNavigationPage();

        // return BlocProvider(
        //   create: (_) => sl<SongPlayerCubit>(),
        //   child: const MainNavigationPage());
      },
    );
  }
}
