import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/common/widgets/button/basic_app_button.dart';
import 'package:mnect/core/configs/assets/app_vectors.dart';
import 'package:mnect/core/configs/theme/app_color.dart';
import 'package:mnect/presentation/choose_mode/pages/choose_mode.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GetStartedPage extends StatelessWidget {
  final VoidCallback? onFinished;

  const GetStartedPage({super.key, this.onFinished});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      body: Stack(
        children: [
          Container(
            padding: EdgeInsets.only(
                top: size.height * 0.16,
                left: size.width * 0.04,
                right: size.width * 0.04),
            color: Colors.black,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Align(
                    alignment: Alignment.topCenter,
                    child: SvgPicture.asset(
                      AppVectors.logo,
                      width: 250,
                      height: 250,
                    )),
                SizedBox(
                  height: size.height * 0.18,
                ),
                Text(
                  'Enjoy Listening To Music',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontSize: 25,
                  ),
                ),
                SizedBox(
                  height: 25,
                ),
                Text(
                  'Step into a world where every melody connects hearts.\n'
                  'Mnect lets you share your vibe, join live channels, and feel music together.\n'
                  'Let\'s make every note a bridge — connecting people through the sound of life.',
                  style: TextStyle(
                    fontWeight: FontWeight.w400,
                    color: const Color.fromARGB(201, 207, 207, 207),
                    fontSize: 13,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(
                  height: 25,
                ),
                BasicAppButton(
                    onPressed: (){
                      // Navigator.push(
                      //     context,
                      //     MaterialPageRoute(
                      //         builder: (BuildContext context) =>
                      //             const ChooseModePage()));
                      // final prefs = await SharedPreferences.getInstance();
                      // await prefs.setBool('hasSeenGetStarted', true);

                      // // rồi điều hướng tiếp (thường đi ChooseMode hoặc về SplashThenRoute)
                      // Navigator.of(context).pushReplacement(
                      //   MaterialPageRoute(builder: (_) => const ChooseModePage()),
                      // );
                      onFinished?.call();
                    },
                    title: 'Get Started')
              ],
            ),
          )
        ],
      ),
    );
  }
}
