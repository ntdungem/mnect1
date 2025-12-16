import 'dart:async';
import 'dart:nativewrappers/_internal/vm/lib/ffi_allocation_patch.dart';
import 'package:dart_firebase_functions/dart_firebase_functions.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:livekit_client/livekit_client.dart';

class LiveKitRoomState {
  final bool connecting;
  final bool connected;
  final String? error;

  const LiveKitRoomState({
    required this.connecting,
    required this.connected,
    this.error,
  });

  factory LiveKitRoomState.initial() =>
      const LiveKitRoomState(connecting: false, connected: false);

  LiveKitRoomState copyWith(
      {bool? connecting, bool? connected, String? error}) {
    return LiveKitRoomState(
      connecting: connecting ?? this.connecting,
      connected: connected ?? this.connected,
      error: error,
    );
  }
}

class LiveKitRoomCubit extends Cubit<LiveKitRoomState> {
  LiveKitRoomCubit({required this.channelId})
      : super(LiveKitRoomState.initial());

  final String channelId;

  Room? _room;
  EventsListener<RoomEvent>? _listener;

  Room? get room => _room;

  Future<void> connect() async {
    if (state.connecting || state.connected) return;
    emit(state.copyWith(connecting: true, error: null));

    try {
      final callable =
          FirebaseFunctions.adminApp..httpsCallable('getLiveKitJoin');
      final res = await callable.call({'channelId': channelId});

      final livekitUrl = res.data['livekitUrl'] as String;
      final token = res.data['token'] as String;

      final room = Room();

      // ✅ Listen events in a version-safe way
      _listener = room.createListener();
      _listener!.listen((event) {
        // ignore: avoid_print
        print('[LiveKit] event=$event');

        if (event is TrackSubscribedEvent) {
          // ignore: avoid_print
          print('[LiveKit] ✅ TrackSubscribed kind=${event.publication.kind}');
        }
      });

      await room.connect(
        livekitUrl,
        token,
        const RoomOptions(
          adaptiveStream: true,
          dynacast: true,
        ),
      );

      _room = room;
      emit(state.copyWith(connecting: false, connected: true));
    } catch (e) {
      emit(state.copyWith(
          connecting: false, connected: false, error: e.toString()));
    }
  }

  Future<void> disconnect() async {
    try {
      _listener?.dispose();
      _listener = null;
      await _room?.disconnect();
      await _room?.dispose();
    } catch (_) {}
    _room = null;
    emit(state.copyWith(connecting: false, connected: false));
  }

  @override
  Future<void> close() async {
    await disconnect();
    return super.close();
  }
}
