import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/common/widgets/appbar/app_bar.dart';
import 'package:mnect/core/configs/assets/app_images.dart';
import 'package:mnect/core/configs/assets/app_vectors.dart';
import 'package:mnect/core/configs/theme/app_color.dart';
import 'package:mnect/presentation/home/widget/curated_playlists.dart';
import 'package:mnect/presentation/home/widget/my_playlists.dart';
import 'package:mnect/presentation/home/widget/new_albums.dart';
import 'package:mnect/presentation/home/widget/new_songs.dart';
import 'package:mnect/presentation/song_player/widget/mini_player.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = context.isDarkMode;
    return Scaffold(
      appBar: BasicAppBar(
        hideBack: true,
        title: SvgPicture.asset(
          AppVectors.logo2,
          height: 50,
          width: 50,
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(mainAxisAlignment: MainAxisAlignment.start, children: [
          _homeTopCard(),
          const SizedBox(
            height: 16,
          ),
          const MyPlaylistsSection(),
          const SizedBox(height: 24),

          // 3️⃣ Albums mới (Section 3)
          const NewAlbumsSection(),
          const SizedBox(height: 24),

          const NewSongsSection(),
          const SizedBox(height: 24),

          const CuratedPlaylistsSection(),
          // const MiniPlayer(),
        ]),
      ),
    );
  }

  Widget _homeTopCard() {
    return Center(
      child: Container(
        height: 140,
        child: Stack(children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: SvgPicture.asset(
              AppVectors.home_top_card,
            ),
          ),
          Align(
            alignment: Alignment.bottomRight,
            child: Padding(
              padding: EdgeInsets.only(right: 60),
              child: Image.asset(AppImages.homeArtist),
            ),
          ),
        ]),
      ),
    );
  }
}
