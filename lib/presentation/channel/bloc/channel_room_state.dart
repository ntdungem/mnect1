import 'package:mnect/data/models/channel/channel.dart';

enum ChannelSyncStatus { connecting, synced, resyncing, error }

class ChannelRoomState {
  final bool loading;
  final bool isHost;
  final ChannelModel? channel;

  final int onlineCount;
  final ChannelSyncStatus syncStatus;
  final String? error;

  const ChannelRoomState({
    required this.loading,
    required this.isHost,
    required this.channel,
    required this.onlineCount,
    required this.syncStatus,
    this.error,
  });

  factory ChannelRoomState.initial() => const ChannelRoomState(
        loading: true,
        isHost: false,
        channel: null,
        onlineCount: 0,
        syncStatus: ChannelSyncStatus.connecting,
      );

  ChannelRoomState copyWith({
    bool? loading,
    bool? isHost,
    ChannelModel? channel,
    int? onlineCount,
    ChannelSyncStatus? syncStatus,
    String? error,
  }) {
    return ChannelRoomState(
      loading: loading ?? this.loading,
      isHost: isHost ?? this.isHost,
      channel: channel ?? this.channel,
      onlineCount: onlineCount ?? this.onlineCount,
      syncStatus: syncStatus ?? this.syncStatus,
      error: error,
    );
  }
}
