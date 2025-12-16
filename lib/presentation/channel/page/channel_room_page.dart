import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/data/sources/channel/channel_firebase_service.dart';

import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_state.dart';

import '../bloc/channel_room_cubit.dart';
import '../bloc/channel_room_state.dart';

class ChannelRoomPage extends StatelessWidget {
  const ChannelRoomPage({super.key, required this.channelId});
  final String channelId;

  @override
  Widget build(BuildContext context) {
    final songPlayer = context.read<SongPlayerCubit>();

//     return BlocProvider(
//       create: (_) => ChannelRoomCubit(
//         channelId: channelId,
//         service: ChannelFirebaseService(FirebaseFirestore.instance),
//         songPlayerCubit: songPlayer,
//         db: FirebaseFirestore.instance,
//       )..init(),
//       child: const _ChannelRoomView(),
//     );
//   }
// }
    return BlocProvider(
      create: (_) => ChannelRoomCubit(
        channelId: channelId,
        service: ChannelFirebaseService(FirebaseFirestore.instance),
        songPlayerCubit: songPlayer,
        db: FirebaseFirestore.instance,
      )..init(),
      child: BlocListener<ChannelRoomCubit, ChannelRoomState>(
        listenWhen: (prev, cur) => prev.channel?.status != cur.channel?.status,
        listener: (context, st) async {
          // ✅ chỉ listener auto-exit, host đã pop ở nút END rồi
          if (st.channel?.status == 'ended' && !st.isHost) {
            await context.read<SongPlayerCubit>().stop();
            if (!context.mounted) return;
            Navigator.of(context).maybePop();
          }
        },
        child: const _ChannelRoomView(),
      ),
    );
  }
}

class _ChannelRoomView extends StatelessWidget {
  const _ChannelRoomView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ChannelRoomCubit, ChannelRoomState>(
      builder: (context, st) {
        final cubit = context.read<ChannelRoomCubit>();

        final ch = st.channel;
        final title = ch?.playlistTitle?.isNotEmpty == true
            ? ch!.playlistTitle!
            : 'Channel';

        return Scaffold(
          appBar: AppBar(
            title: Text(title),
            actions: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text('${st.onlineCount} online'),
                ),
              ),
              // if (st.isHost)
              //   IconButton(
              //     icon: const Icon(Icons.stop_circle_outlined),
              //     onPressed: () => cubit.hostEndChannel(),
              //   ),
              if (st.isHost)
                TextButton(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('End channel'),
                        content: const Text(
                            'Kết thúc channel cho tất cả mọi người?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('END'),
                          ),
                        ],
                      ),
                    );

                    if (ok == true) {
                      await cubit.hostEndChannel();
                      if (context.mounted) Navigator.pop(context);
                    }
                  },
                  child: const Text('END'),
                ),

            ],
          ),
          body: st.loading
              ? const Center(child: CircularProgressIndicator())
              : _Body(),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final room = context.watch<ChannelRoomCubit>().state;
    final isHost = room.isHost;

    return BlocBuilder<SongPlayerCubit, SongPlayerState>(
      builder: (context, ps) {
        final player = context.read<SongPlayerCubit>();
        final song = player.currentSong;

        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Sync badge
              Align(
                alignment: Alignment.centerLeft,
                child: _SyncBadge(status: room.syncStatus),
              ),
              const SizedBox(height: 12),

              // Now playing
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        width: 220,
                        height: 220,
                        child: Image.network(
                          song?.albumCoverUrl?.isNotEmpty == true
                              ? song!.albumCoverUrl!
                              : song?.imageUrl ?? '',
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              Container(color: Colors.grey[800]),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      song?.title ?? '…',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      (song?.artistNames != null &&
                              song!.artistNames!.isNotEmpty)
                          ? song.artistNames!.join(', ')
                          : 'Unknown artist',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.grey.shade500),
                    ),
                  ],
                ),
              ),

              // Progress + controls
              _Progress(ps: ps),

              const SizedBox(height: 18),

              if (isHost) _HostControls(ps: ps) else _ListenerControls(),

              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.ps});
  final SongPlayerState ps;

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SongPlayerCubit>();
    final song = cubit.currentSong;
    final fallbackSeconds = song?.duration ?? 0;

    final total = ps.duration.inSeconds > 0
        ? ps.duration
        : Duration(seconds: fallbackSeconds);

    final pos = ps.position;

    final max = total.inSeconds > 0 ? total.inSeconds.toDouble() : 1.0;
    var cur = pos.inSeconds.toDouble().clamp(0.0, max);

    return Column(
      children: [
        Slider(
          value: cur,
          max: max,
          onChanged: context.read<ChannelRoomCubit>().state.isHost
              ? (v) {
                  context
                      .read<ChannelRoomCubit>()
                      .hostSeek(Duration(seconds: v.toInt()));
                }
              : null,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(_fmt(pos), style: TextStyle(color: Colors.grey.shade500)),
            Text(_fmt(total), style: TextStyle(color: Colors.grey.shade500)),
          ],
        ),
      ],
    );
  }
}

class _HostControls extends StatelessWidget {
  const _HostControls({required this.ps});
  final SongPlayerState ps;

  @override
  Widget build(BuildContext context) {
    final roomCubit = context.read<ChannelRoomCubit>();
    final player = context.read<SongPlayerCubit>();

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          icon: Icon(
            Icons.skip_previous_rounded,
            color: player.hasPrevious ? Colors.black : Colors.grey,
            size: 34,
          ),
          onPressed: player.hasPrevious ? roomCubit.hostPrev : null,
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: roomCubit.hostTogglePlayPause,
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.black,
            ),
            child: Icon(
              ps.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: 38,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 12),
        IconButton(
          icon: Icon(
            Icons.skip_next_rounded,
            color: player.hasNext ? Colors.black : Colors.grey,
            size: 34,
          ),
          onPressed: player.hasNext ? roomCubit.hostNext : null,
        ),
      ],
    );
  }
}

class _ListenerControls extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          'You are listening. Host controls playback.',
          style: TextStyle(color: Colors.grey.shade600),
        ),
      ],
    );
  }
}

class _SyncBadge extends StatelessWidget {
  const _SyncBadge({required this.status});
  final ChannelSyncStatus status;

  @override
  Widget build(BuildContext context) {
    String text;
    switch (status) {
      case ChannelSyncStatus.connecting:
        text = 'Connecting…';
        break;
      case ChannelSyncStatus.synced:
        text = 'Synced';
        break;
      case ChannelSyncStatus.resyncing:
        text = 'Resyncing…';
        break;
      case ChannelSyncStatus.error:
        text = 'Error';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text, style: const TextStyle(fontSize: 12)),
    );
  }
}
