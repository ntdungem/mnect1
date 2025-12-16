import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/core/configs/theme/app_color.dart';
import 'package:mnect/presentation/artist/page/artist_page.dart';
import 'package:mnect/presentation/channel/page/channel_hub_page.dart';
import 'package:mnect/presentation/home/pages/home.dart';
import 'package:mnect/presentation/profile/profile_page.dart';
import 'package:mnect/presentation/search/bloc/search_cubit.dart';
import 'package:mnect/presentation/search/page/search_page.dart';
import 'package:mnect/presentation/setting/setting_page.dart';
import 'package:mnect/presentation/song_player/widget/mini_player.dart';
import 'package:mnect/service_locator.dart';

class MainNavigationPage extends StatefulWidget {
  const MainNavigationPage({super.key});

  @override
  State<MainNavigationPage> createState() => _MainNavigationPageState();
}

class _MainNavigationPageState extends State<MainNavigationPage> {
  int _currentIndex = 0;

  // Mỗi tab có 1 Navigator riêng
  final _navigatorKeys = <int, GlobalKey<NavigatorState>>{
    0: GlobalKey<NavigatorState>(),
    1: GlobalKey<NavigatorState>(),
    2: GlobalKey<NavigatorState>(),
    3: GlobalKey<NavigatorState>(),
    4: GlobalKey<NavigatorState>(),
    5: GlobalKey<NavigatorState>(),
  };

  @override
  Widget build(BuildContext context) {
    // final bgColor = Colors.black; // hoặc context.isDarkMode ? ... : ...
    final theme = Theme.of(context);
    final isDark = context.isDarkMode; 
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _buildTabNavigator(
            index: 0,
            child: const HomePage(),
          ),
          _buildTabNavigator(
            index: 1,
            // child: const SearchPage(),
            child: BlocProvider(
              create:(context) => sl<SearchCubit>(),
              child: const SearchPage(), )
          ),
          _buildTabNavigator(
            index: 2,
            child: const ChannelHubPage(),
          ),
          _buildTabNavigator(
            index: 3,
            child: const UserProfilePage(),
          ),
          // _buildTabNavigator(
          //   index: 4,
          //   child: ArtistProfilePage(
          //     name: 'BLACKPINK', 
          //     coverUrl: 'https://firebasestorage.googleapis.com/v0/b/mnect01.firebasestorage.app/o/covers%2Fartists%2Fblackpink_covers.jpg?alt=media', 
          //     followers: 51234098),
          // ),
          _buildTabNavigator(
            index: 4,
            child: const SettingsPage(),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MiniPlayer(), // 👈 hiện/ẩn tự động theo queue
            BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: (index) {
                if (index == _currentIndex) {
                  // Nếu bấm lại tab hiện tại, pop về route đầu tiên của tab
                  _navigatorKeys[index]!
                      .currentState
                      ?.popUntil((route) => route.isFirst);
                } else {
                  setState(() {
                    _currentIndex = index;
                  });
                }
              },
              type: BottomNavigationBarType.fixed,
              backgroundColor: isDark?Colors.black:Colors.white,
              selectedItemColor: AppColor.primary,
              unselectedItemColor: isDark ? Colors.white70 : Colors.black54,
              showUnselectedLabels: true,
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.search_rounded),
                  label: 'Search',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.podcasts_outlined),
                  label: 'Channel',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person_rounded),
                  label: 'User Profile',
                ),
                // BottomNavigationBarItem(
                //   icon: Icon(Icons.person_rounded),
                //   label: 'Artist Profile',
                // ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.settings),
                  label: 'Setting',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabNavigator({
    required int index,
    required Widget child,
  }) {
    return Offstage(
      offstage: _currentIndex != index,
      child: Navigator(
        key: _navigatorKeys[index],
        onGenerateRoute: (settings) {
          return MaterialPageRoute(
            builder: (_) => child,
            settings: settings,
          );
        },
      ),
    );
  }
}

