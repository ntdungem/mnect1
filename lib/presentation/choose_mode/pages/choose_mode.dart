import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mnect/common/widgets/button/basic_app_button.dart';
import 'package:mnect/core/configs/assets/app_vectors.dart';
import 'package:mnect/core/configs/theme/app_color.dart';
import 'package:mnect/presentation/auth/pages/signup_or_signin.dart';
import 'package:mnect/presentation/choose_mode/bloc/theme_cubit.dart';
import 'package:mnect/presentation/splash/pages/splash_then_route.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ChooseModePage extends StatelessWidget {
  const ChooseModePage({super.key, this.onFinished});
    final VoidCallback? onFinished;


  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final theme = Theme.of(context);
    return Scaffold(
        body: BlocBuilder<ThemeCubit, ThemeMode>(builder: (context, mode) {
      final bool isDark = mode == ThemeMode.dark;
      final Color bgColor = isDark ? Colors.black : Colors.white;
      final Color titleColor = isDark ? AppColor.primary : AppColor.primary;
      return Stack(
        children: [
          AnimatedContainer(
            duration: const Duration(microseconds: 220),
            curve: Curves.easeOut,
            padding: EdgeInsets.only(top: size.height*0.165, left: size.width*0.04, right: size.width * 0.04),
            // color: Colors.black,
            color: bgColor,
            child: Column(
              children: [
                Align(
                    alignment: Alignment.topCenter,
                    child: SvgPicture.asset(
                      AppVectors.logo,
                      width: 250,
                      height: 250,
                    )),
                SizedBox(
                  height: size.height*0.15,
                ),
                Text(
                  'Choose Mode',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: titleColor,
                    // color: AppColor.primary,
                    fontSize: 30,
                  ),
                ),
                SizedBox(
                  height: 35,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Column(
                      children: [
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            context.read<ThemeCubit>().setLight();
                            // context
                            //     .read<ThemeCubit>()
                            //     .updateTheme(ThemeMode.light);
                          },
                          child: ClipOval(
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                              child: Container(
                                height: 70,
                                width: 70,
                                decoration: BoxDecoration(
                                    color: const Color.fromARGB(80, 59, 59, 59),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: mode == ThemeMode.light
                                          ? AppColor.primary
                                          : Colors.transparent,
                                      width: mode == ThemeMode.light ? 2 : 0,
                                    )),
                                child: SvgPicture.asset(
                                  AppVectors.sun,
                                  fit: BoxFit.none,
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          height: 15,
                        ),
                        Text(
                          'Light',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w500,
                            // color: AppColor.primary,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(
                      width: 40,
                    ),
                    Column(
                      children: [
                        GestureDetector(
                          onTap: () {
                            context
                                .read<ThemeCubit>()
                                .updateTheme(ThemeMode.dark);
                          },
                          child: ClipOval(
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                              child: Container(
                                height: 70,
                                width: 70,
                                decoration: BoxDecoration(
                                    color: const Color.fromARGB(80, 59, 59, 59),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: mode == ThemeMode.dark
                                          ? AppColor.primary
                                          : Colors.transparent,
                                      width: mode == ThemeMode.dark ? 2 : 0,
                                    )),
                                child: SvgPicture.asset(
                                  AppVectors.moon,
                                  fit: BoxFit.none,
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          height: 15,
                        ),
                        Text(
                          'Dark',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w500,
                            // color: AppColor.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                SizedBox(
                  height: 35,
                ),
                BasicAppButton(
                    onPressed: () {
                      // Navigator.push(
                      //     context,
                      //     MaterialPageRoute(
                      //         builder: (BuildContext context) =>
                      //             const SignupOrSignin()));
                      // final prefs = await SharedPreferences.getInstance();
                      // await prefs.setBool('hasChosenMode', true);

                      // // bạn cũng lưu themeMode ở đây (nếu ThemeCubit đang làm)
                      // Navigator.of(context).pushReplacement(
                      //   MaterialPageRoute(
                      //       builder: (_) => const SplashThenRoute()),
                      // );
                      onFinished?.call();

                    },
                    title: 'Continue')
              ],
            ),
          )
        ],
      );
    }));
  }
}
