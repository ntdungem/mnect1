import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/common/widgets/appbar/app_bar.dart';
import 'package:mnect/common/widgets/bottom_sheet/add_to_playlist_sheet.dart';
import 'package:mnect/core/configs/theme/app_color.dart';
import 'package:mnect/data/sources/playlists/playlists_firebase_service.dart';
import 'package:mnect/domain/entities/playlists/playlists.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_state.dart';
import 'package:mnect/service_locator.dart';
import 'package:palette_generator/palette_generator.dart';

class SongPlayerPage extends StatefulWidget {
  final SongEntity song;
  final String? albumCoverUrl;

  const SongPlayerPage({
    Key? key,
    required this.song,
    this.albumCoverUrl,
  }) : super(key: key);

  @override
  State<SongPlayerPage> createState() => _SongPlayerPageState();
}

class _SongPlayerPageState extends State<SongPlayerPage> {
  late Future<PaletteGenerator?> _paletteFuture;
  String? _currentPaletteKey;
  String _songKey(SongEntity song) {
    return song.audioUrl ?? song.title; // audioUrl ưu tiên, fallback title
  }


  @override
  void initState() {
    super.initState();
    final song = context.read<SongPlayerCubit>().currentSong ?? widget.song;
    _currentPaletteKey = _songKey(song);
    _paletteFuture = _generatePalette(song);
  }

  String _getCoverUrl() {
    // ⚠️ Giả sử SongEntity có field:
    // type: String ('single' | 'album-track')
    // imageUrl: String?
    final dynamic song = widget.song;

    final String? type = song.type as String?;
    final String? songImageUrl = song.imageUrl as String?;
    final String? albumCoverUrl = widget.albumCoverUrl;

    if (type == 'single') {
      // Single: ưu tiên ảnh riêng của bài hát
      if (songImageUrl != null && songImageUrl.isNotEmpty) return songImageUrl;
      if (albumCoverUrl != null && albumCoverUrl.isNotEmpty) {
        return albumCoverUrl;
      }
    } else {
      // Album-track (hoặc type khác): ưu tiên cover album
      if (albumCoverUrl != null && albumCoverUrl.isNotEmpty) {
        return albumCoverUrl;
      }
      if (songImageUrl != null && songImageUrl.isNotEmpty) return songImageUrl;
    }

    return songImageUrl ?? albumCoverUrl ?? '';
  }

  Future<PaletteGenerator?> _generatePalette(SongEntity song) async {
    // final String imageUrl = _getCoverUrl();
    // final cubit = context.read<SongPlayerCubit>();
    // final song = cubit.currentSong;

    final String imageUrl = (song!.albumCoverUrl?.isNotEmpty == true)
        ? song.albumCoverUrl!
        : song.imageUrl ?? "";

    if (imageUrl.isEmpty) return null;

    try {
      return await PaletteGenerator.fromImageProvider(
        NetworkImage(imageUrl),
        size: const Size(200, 200),
        maximumColorCount: 12,
      );
    } catch (e) {
      debugPrint("Palette error: $e");
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    // final song = widget.song;
    // final songPlayerCubit = context.read<SongPlayerCubit>();

    // final String audioUrl = song.audioUrl ?? '';
    return BlocListener<SongPlayerCubit, SongPlayerState>(
      listener:(context, state) {
        // final song = songPlayerCubit.currentSong;
        final song = context.read<SongPlayerCubit>().currentSong ?? widget.song;
        final newKey = _songKey(song!);
        if (newKey != _currentPaletteKey) {
        _currentPaletteKey = newKey;
        setState(() {
          _paletteFuture = _generatePalette(song); // 🔥 load palette cho bài mới
        });
      }
    },
      child: Scaffold(
          body: FutureBuilder<PaletteGenerator?>(
              future: _paletteFuture,
              builder: (context, snapshot) {
                final Color baseColor = snapshot.data?.dominantColor?.color ??
                    snapshot.data?.vibrantColor?.color ??
                    const Color(0xFF121212);

                return Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          baseColor,
                          baseColor.withOpacity(0.8),
                          // const Color.fromARGB(255, 0, 0, 0),
                        ],
                      ),
                    ),
                    child: SafeArea(
                        child: Column(children: [
                      // Dùng BasicAppBar như bạn muốn
                      BasicAppBar(
                        title: const Text(
                          'Now playing',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),

                      // const SizedBox(height: 24),

                      // Ảnh cover vuông, bo góc, ở giữa
                      Expanded(
                          child: BlocBuilder<SongPlayerCubit, SongPlayerState>(
                            builder:(context, state) {
                              // final cubit = context.read<SongPlayerCubit>();
                              // final song = cubit.currentSong;
                              final song =
                              context.read<SongPlayerCubit>().currentSong ??
                                  widget.song;
                              return Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const SizedBox(
                                    height: 24,
                                  ),
                                  SizedBox(
                                    height: screenWidth * 0.7,
                                    child: Center(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(20),
                                        child: AspectRatio(
                                          aspectRatio: 1, // vuông
                                          child: Image.network(
                                            song?.albumCoverUrl?.isNotEmpty == true
                                                ? song!.albumCoverUrl!
                                                : song!.imageUrl ?? "",
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                Container(color: Colors.grey[800]),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                  const SizedBox(height: 24),
                                  // Thông tin bài hát
                                  _buildSongInfo(song),

                                  const SizedBox(height: 16),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 20),
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child:
                                        IconButton(
                                      icon: const Icon(Icons.playlist_add),
                                      onPressed: () {
                                        final playlistsService =
                                            sl<PlaylistsFirebaseService>();
                                        // final currentSong = state
                                        //     .currentSong; // tuỳ cách bạn lưu trong cubit
                                        if (song != null) {
                                          showAddToPlaylistSheet(
                                            context,
                                            song: song,
                                            playlistsService: playlistsService,
                                          );
                                        }
                                      },
                                    ),
                                     
                                    ),
                                  ),

                                  // Thanh progress (UI trước, tí nữa mới nối cubit)
                                  // _buildProgressSection(),
                                  _buildProgressAndControlsSection(state),
                            
                                ],
                              );},
                          ),
                ),],),),
                    
                      );},),),
    );
  }

  Widget _buildSongInfo(SongEntity song) {
    final SongEntity s = song;
    final List<dynamic>? artistNames = s.artistNames as List<dynamic>?;
    final artistText =
        (song.artistNames != null && song.artistNames!.isNotEmpty)
            ? song.artistNames!.join(', ')
            : 'Unknown artist';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            song.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            artistText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey.shade400,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildProgressAndControlsSection(SongPlayerState state) {
    final cubit = context.read<SongPlayerCubit>();
    // final song = cubit.currentSong;
    final song = context.read<SongPlayerCubit>().currentSong ?? widget.song;


    final int fallbackSeconds = song!.duration ?? 0;

    // tổng thời lượng
    final Duration totalFromState = state.duration;
    final Duration total = totalFromState.inSeconds > 0
        ? totalFromState
        : Duration(seconds: fallbackSeconds);

    // vị trí hiện tại
    final Duration position = state.position;

    final bool isSeekable = total.inSeconds > 0;

    double maxSeconds = isSeekable ? total.inSeconds.toDouble() : 1.0;

    double currentSeconds = isSeekable ? position.inSeconds.toDouble() : 0.0;

    if (currentSeconds > maxSeconds) {
      currentSeconds = maxSeconds;
    } else if (currentSeconds < 0) {
      currentSeconds = 0;
    }
    currentSeconds = currentSeconds.clamp(0.0, maxSeconds) as double;

    final bool hasNext = cubit.hasNext;
    final bool hasPrevious = cubit.hasPrevious;
    // final bool hasNext = song!.hasNext;
    // final bool hasPrevious = cubit.hasPrevious;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          // Slider
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            ),
            child: Slider(
              value: currentSeconds,
              max: maxSeconds,
              onChanged: isSeekable
                  ? (value) {
                      cubit.seek(Duration(seconds: value.toInt()));
                    }
                  : null,
              activeColor: AppColor.primary,
              inactiveColor: Colors.white24,
            ),
          ),

          // thời gian
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatDuration(position),
                style: TextStyle(
                  color: Colors.grey.shade400,
                  fontSize: 12,
                ),
              ),
              Text(
                formatDuration(total),
                style: TextStyle(
                  color: Colors.grey.shade400,
                  fontSize: 12,
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Hàng nút prev / play / next
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // prev
              IconButton(
                icon: Icon(
                  Icons.skip_previous_rounded,
                  color: hasPrevious ? Colors.white : Colors.white38,
                  size: 30,
                ),
                onPressed: hasPrevious ? () => cubit.playPrevious() : null,
              ),

              const SizedBox(width: 24),

              // play / pause
              GestureDetector(
                onTap: () => cubit.togglePlayPause(),
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                  ),
                  child: Icon(
                    state.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    size: 38,
                    color: AppColor.primary,
                  ),
                ),
              ),

              const SizedBox(width: 24),

              // next
              IconButton(
                icon: Icon(
                  Icons.skip_next_rounded,
                  color: hasNext ? Colors.white : Colors.white38,
                  size: 30,
                ),
                onPressed: hasNext ? () => cubit.playNext() : null,
              ),
            ],
          ),
        ],
      ),
    );
  }


  String formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    return '${minutes.toString().padLeft(2, '0')}'
        ':'
        '${seconds.toString().padLeft(2, '0')}';
  }
}
