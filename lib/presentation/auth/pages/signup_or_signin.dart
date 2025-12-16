import 'dart:ffi';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/common/widgets/appbar/app_bar.dart';
import 'package:mnect/common/widgets/button/basic_app_button.dart';
import 'package:mnect/core/configs/assets/app_vectors.dart';
import 'package:mnect/core/configs/theme/app_color.dart';
import 'package:mnect/presentation/auth/pages/signin.dart';
import 'package:mnect/presentation/auth/pages/signup.dart';

class SignupOrSignin extends StatelessWidget {
  const SignupOrSignin({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        body: Stack(children: [
      const BasicAppBar(),
      // Container(
      //   padding: EdgeInsets.only(top: 165, bottom: 40, left: 40, right: 40),
      //   color: Colors.black,),
      Align(
        alignment: Alignment.center,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SvgPicture.asset(
                AppVectors.logo2,
                width: 70,
                height: 70,
                fit: BoxFit.contain,
              ),
              SizedBox(
                height: 55,
              ),
              Text(
                'Unlock your own private \n music dimension.',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  // color: AppColor.primary,
                  fontSize: 25,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(
                height: 21,
              ),
              Text(
                'Your sound, your vibe, your sanctuary.\n'
                'Let the music shape a space that\'s entirely yours.',
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: Colors.grey,
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(
                height: 30,
              ),
              Row(
                children: [
                  Expanded(
                    flex: 1,
                    child: BasicAppButton(
                        onPressed: () {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (BuildContext context) =>
                                      SignUpPage()));
                        },
                        title: 'Register'),
                  ),
                  SizedBox(
                    width: 20,
                  ),
                  Expanded(
                    child: TextButton(
                        onPressed: () {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (BuildContext context) =>
                                      SignInPage()));
                        },
                        child: Text(
                          'Sign in',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: context.isDarkMode
                                ? Colors.white
                                : Colors.black,
                          ),
                        )),
                  )
                ],
              )
            ],
          ),
        ),
      ),
    ]));
  }
}
