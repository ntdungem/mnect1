import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/presentation/artist/page/artist_page.dart';
import 'package:mnect/presentation/home/widget/album_detail.dart';
import 'package:mnect/presentation/home/widget/playlist_detail.dart';
import 'package:mnect/presentation/search/bloc/search_cubit.dart';
import 'package:mnect/presentation/search/bloc/search_state.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';
import 'package:mnect/presentation/song_player/pages/song_player.dart';


enum SearchItemType {
  artist,
  album,
  song,
  playlist,
}

class SearchItemViewModel {
  final String id;
  final SearchItemType type;
  final String title;
  final String? imageUrl; // avatar / cover
  final String? subtitle; // ví dụ: 'Nghệ sĩ', 'album', 'bài hát', 'playlist'
  final SongEntity? song;

  const SearchItemViewModel({
    required this.id,
    required this.type,
    required this.title,
    this.imageUrl,
    this.subtitle,
    this.song,
  });

  bool get isArtist => type == SearchItemType.artist;

  String get typeLabel {
    if (subtitle != null && subtitle!.isNotEmpty) return subtitle!;
    switch (type) {
      case SearchItemType.artist:
        return 'Artist';
      case SearchItemType.album:
        return 'Album';
      case SearchItemType.song:
        return 'Song';
      case SearchItemType.playlist:
        return 'Playlist';
    }
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;

    final Color bgColor = isDark ? Colors.black : Colors.white;
    final Color textColor = isDark ? Colors.white : Colors.black;
    final Color secondaryTextColor = isDark ? Colors.white70 : Colors.black54;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 16,
        title: _buildSearchField(textColor, secondaryTextColor),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: _buildBody(textColor, secondaryTextColor),
      ),
    );
  }

  // Thanh search đơn giản, mượt mà
  Widget _buildSearchField(Color textColor, Color hintColor) {
    return Container(
      decoration: BoxDecoration(
        color: textColor.withOpacity(0.06),
        borderRadius: BorderRadius.circular(999),
      ),
      child: TextField(
        controller: _controller,
        onChanged: (value) {
          setState(() {
            _query = value.trim();
          });

          // TODO: gọi BLoC / Cubit search ở đây
          context.read<SearchCubit>().onQueryChanged(value);
        },
        style: TextStyle(
          color: textColor,
          fontSize: 16,
        ),
        cursorColor: textColor,
        decoration: InputDecoration(
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          border: InputBorder.none,
          hintText: 'Searching for artists, songs, albums,...',
          hintStyle: TextStyle(
            color: hintColor,
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 22,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 40,
          ),
          suffixIcon: _query.isNotEmpty
              ? IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                  ),
                  onPressed: () {
                    _controller.clear();
                    setState(() {
                      _query = '';
                    });
                    // TODO: clear kết quả search nếu dùng BLoC
                    context.read<SearchCubit>().onQueryChanged('');
                  },
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildBody(Color textColor, Color secondaryTextColor) {
    return BlocBuilder<SearchCubit, SearchState>(
      builder: (context, state) {
        if (state.query.isEmpty) {
          return _buildEmptyState(textColor, secondaryTextColor);
        }
        if (state.isLoading && state.results.isEmpty) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }
        if (state.errorMessage != null && state.results.isEmpty) {
          return _buildErrorState(
              textColor, secondaryTextColor, state.errorMessage!);
        }

        if (state.results.isEmpty) {
          return _buildNoResult(textColor, secondaryTextColor);
        }

        return ListView.separated(
          padding: const EdgeInsets.only(top: 16, bottom: 16),
          itemCount: state.results.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final item = state.results[index];
            return SearchResultTile(
              item: item,
              onTap: () async {
                switch (item.type) {
                  case SearchItemType.artist:
                    // TODO: push ArtistDetailPage(artistId: item.id)
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => ArtistProfilePage(
                                  artistId: item.id,
                                )
                            ));
                    break;
                  case SearchItemType.album:
                    // TODO: push AlbumDetailPage(albumId: item.id)
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AlbumDetailPage(albumId: item.id),
                      ),
                    );
                    break;
                  case SearchItemType.song:
                    // TODO: mở player / queue với songId = item.id
                    final song = item.song;
                    if (song == null)
                      return; // fail-safe, nhưng bình thường luôn có

                    final player = context.read<SongPlayerCubit>();

                    // Cách đơn giản: queue = 1 bài (bài bạn vừa bấm)
                    // player.setQueueAndPlay(
                    //   queue: [song],
                    //   initialIndex: 0,
                    // );
                      await player.playRadioFromSong(song);


                    Navigator.of(context, rootNavigator: true).push(
                      MaterialPageRoute(
                        builder: (_) => SongPlayerPage(
                          song: song,
                          // nếu SongPlayerPage cần thêm albumCoverUrl thì:
                          albumCoverUrl: song.coverUrl,
                        ),
                      ),
                    );
                    break;
                  case SearchItemType.playlist:
                    // TODO: push PlaylistDetailPage(playlistId: item.id)
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PlaylistDetailPage(playlistId: item.id),
                      ),
                    );
                    break;
                }
              },
            );
          },
        );
      },
    );
  }

  Widget _buildErrorState(
      Color textColor, Color secondaryTextColor, String message) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 64,
            color: secondaryTextColor,
          ),
          const SizedBox(height: 12),
          Text(
            'Có lỗi xảy ra',
            style: TextStyle(
              color: textColor,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: secondaryTextColor,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(Color textColor, Color secondaryTextColor) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search_rounded,
            size: 64,
            color: secondaryTextColor,
          ),
          const SizedBox(height: 12),
          Text(
            'Searching everything in Mnect',
            style: TextStyle(
              color: textColor,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Album, song, artist…\nEnter any word to start.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: secondaryTextColor,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResult(Color textColor, Color secondaryTextColor) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 64,
            color: secondaryTextColor,
          ),
          const SizedBox(height: 12),
          Text(
            'Can\'t find any thing',
            style: TextStyle(
              color: textColor,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Trying to use more precise words',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: secondaryTextColor,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class SearchResultTile extends StatelessWidget {
  final SearchItemViewModel item;
  final VoidCallback? onTap;

  const SearchResultTile({
    super.key,
    required this.item,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : Colors.black;
    final Color secondaryTextColor = isDark ? Colors.white70 : Colors.black54;

    final bool isArtist = item.type == SearchItemType.artist;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Row(
          children: [
            // Avatar / Cover
            isArtist ? _buildArtistAvatar() : _buildMusicCover(),
            const SizedBox(width: 12),
            // Texts
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.typeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: secondaryTextColor,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.more_vert_rounded,
              size: 20,
              color: secondaryTextColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildArtistAvatar() {
        final placeholder = Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.grey.shade800,
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.person_rounded,
        size: 24,
        color: Colors.white70,
      ),
    );

    if (item.imageUrl == null || item.imageUrl!.isEmpty) {
      return ClipOval(child: placeholder);
    }

    return ClipOval(
      child: Image.network(
        item.imageUrl!,
        width: 48,
        height: 48,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder,
      ),
    );

  }

  Widget _buildMusicCover() {
    final placeholder = Container(
      alignment: Alignment.center,
      color: Colors.grey.shade800,
      child: const Icon(
        Icons.music_note_rounded,
        size: 24,
        color: Colors.white70,
      ),
    );

    if (item.imageUrl == null || item.imageUrl!.isEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox.square(
          dimension: 48,
          child: placeholder,
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox.square(
        dimension: 48,
        child: Image.network(
          item.imageUrl!,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => placeholder,
        ),
      ),
    );

  }
}
