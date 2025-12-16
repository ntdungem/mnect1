import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mnect/common/widgets/appbar/app_bar.dart';
import 'package:mnect/common/widgets/button/basic_app_button.dart';
import 'package:mnect/core/configs/assets/app_vectors.dart';
import 'package:mnect/core/configs/constants/app_url.dart';
import 'package:mnect/data/models/auth/create_user_req.dart';
import 'package:mnect/domain/usecases/auth/signup.dart';
import 'package:mnect/presentation/auth/pages/signin.dart';
import 'package:mnect/presentation/home/pages/home.dart';
import 'package:mnect/presentation/main/main_navigation_page.dart';
import 'package:mnect/service_locator.dart';

class SignUpPage extends StatelessWidget {
  SignUpPage({super.key});

  final TextEditingController _fullName = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();

  // Future<void> ensureMyFavoritesPlaylist(String uid) async {
  //   final firestore = FirebaseFirestore.instance;

  //   final userRef = firestore.collection('users').doc(uid);
  //   final userSnap = await userRef.get();
  //   final userData = userSnap.data() ?? {};

  //   // Nếu đã có myFavPlaylistId thì thôi
  //   final existingId = userData['myFavPlaylistId'] as String?;
  //   if (existingId != null) return;

  //   final playlistId = 'my-fav-$uid';
  //   final playlistRef = firestore.collection('playlists').doc(playlistId);

  //   await playlistRef.set({
  //     'title': 'My Favorites',
  //     'ownerId': uid,
  //     'isPublic': false,
  //     'isSystem': true,
  //     'systemKey': 'my-fav',
  //     'songIds': [],
  //     'coverUrl': AppUrl.coversMyFavPlaylist, // hoặc null
  //     'createdAt': FieldValue.serverTimestamp(),
  //   });

  //   await userRef.update({
  //     'myFavPlaylistId': playlistId,
  //   });
  // }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: _signInText(context),
      appBar: BasicAppBar(
        title: SvgPicture.asset(
          AppVectors.logo2,
          height: 50,
          width: 50,
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 50),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _registerText(),
            const SizedBox(
              height: 50,
            ),
            _fullNameFeild(context),
            const SizedBox(
              height: 20,
            ),
            _emailFeild(context),
            const SizedBox(
              height: 20,
            ),
            _passwordFeild(context),
            const SizedBox(
              height: 20,
            ),
            BasicAppButton(
                onPressed: () async {
                  var result = await sl<SignupUsecase>().call(
                      params: CreateUserReq(
                          email: _email.text.toString(),
                          fullName: _fullName.text.toString(),
                          password: _password.text.toString()));
                  result.fold((l) {
                    var snackBar = SnackBar(content: Text((l)));
                    ScaffoldMessenger.of(context).showSnackBar(snackBar);
                  }, (r) async {
                    // final uid = FirebaseAuth.instance.currentUser?.uid;
                    // if (uid != null) {
                    //   // await ensureMyFavoritesPlaylist(uid);
                    // }
                    // if (!context.mounted) return;
                    // Navigator.pushAndRemoveUntil(
                    //     context,
                    //     MaterialPageRoute(
                    //         builder: (BuildContext context) =>
                    //             const MainNavigationPage()),
                    //     (route) => false);
                    if (!context.mounted) return;
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  });
                },
                title: 'Create Account')
          ],
        ),
      ),
    );
  }

  Widget _registerText() {
    return Text(
      'Register',
      style: TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 25,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _fullNameFeild(BuildContext context) {
    return TextField(
      controller: _fullName,
      decoration: const InputDecoration(hintText: 'Full Name')
          .applyDefaults(Theme.of(context).inputDecorationTheme),
    );
  }

  Widget _emailFeild(BuildContext context) {
    return TextField(
      controller: _email,
      decoration: const InputDecoration(hintText: 'Email')
          .applyDefaults(Theme.of(context).inputDecorationTheme),
    );
  }

  Widget _passwordFeild(BuildContext context) {
    return TextField(
      controller: _password,
      decoration: const InputDecoration(hintText: 'Password')
          .applyDefaults(Theme.of(context).inputDecorationTheme),
    );
  }

  Widget _signInText(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 30,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Do you have an account?',
            style: TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 14,
            ),
          ),
          TextButton(
              onPressed: () {
                Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                        builder: (BuildContext context) => SignInPage()));
              },
              child: Text(
                'Sign In',
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ))
        ],
      ),
    );
  }
}
