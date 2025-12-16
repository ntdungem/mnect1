// import 'dart:math';

// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:flutter/foundation.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';

// import 'dart:ui' as ui;
// // ignore: avoid_web_libraries_in_flutter
// import 'dart:html' as html;

// /// Dùng cho dialog hiển thị danh sách track của album request.
// /// Bạn có thể truyền tracks là List<SongEntity> hoặc model track của bạn miễn có:
// /// - title
// /// - audioUrl
// /// - duration
// /// - teaserStart, teaserDuration
// /// - price
// /// - artistIds hoặc artistNames
// class TrackPreview {
//   final String title;
//   final String? audioUrl;
//   final int? duration;
//   final int? teaserStart;
//   final int? teaserDuration;
//   final int? price;

//   /// ưu tiên artistNames nếu bạn đã JOIN sẵn
//   final List<String>? artistNames;

//   /// nếu chỉ có artistIds, dialog sẽ fetch names từ collection `artists` (field `name`)
//   final List<String>? artistIds;

//   TrackPreview({
//     required this.title,
//     this.audioUrl,
//     this.duration,
//     this.teaserStart,
//     this.teaserDuration,
//     this.price,
//     this.artistNames,
//     this.artistIds,
//   });
// }

// /// Call ở nơi bạn đang bấm "View tracks"
// Future<void> showAlbumTracksDialog(
//   BuildContext context, {
//   required List<TrackPreview> tracks,
//   FirebaseFirestore? firestore,
// }) async {
//   await showDialog(
//     context: context,
//     builder: (context) => _AlbumTracksDialog(
//       tracks: tracks,
//       firestore: firestore ?? FirebaseFirestore.instance,
//     ),
//   );
// }

// class _AlbumTracksDialog extends StatefulWidget {
//   const _AlbumTracksDialog({
//     required this.tracks,
//     required this.firestore,
//   });

//   final List<TrackPreview> tracks;
//   final FirebaseFirestore firestore;

//   @override
//   State<_AlbumTracksDialog> createState() => _AlbumTracksDialogState();
// }

// class _AlbumTracksDialogState extends State<_AlbumTracksDialog> {
//   final Map<String, String> _artistNameCache = {}; // artistId -> name

//   Future<String> _resolveArtists(TrackPreview t) async {
//     // 1) nếu track đã có names -> dùng luôn
//     final names =
//         (t.artistNames ?? []).where((e) => e.trim().isNotEmpty).toList();
//     if (names.isNotEmpty) return names.join(', ');

//     // 2) nếu không có ids -> "-"
//     final ids = (t.artistIds ?? []).where((e) => e.trim().isNotEmpty).toList();
//     if (ids.isEmpty) return '-';

//     // 3) fetch tên từ Firestore artists
//     // Firestore whereIn max 10 -> chunk
//     final missing =
//         ids.where((id) => !_artistNameCache.containsKey(id)).toList();
//     if (missing.isNotEmpty) {
//       const chunkSize = 10;
//       for (var i = 0; i < missing.length; i += chunkSize) {
//         final chunk = missing.sublist(i, min(i + chunkSize, missing.length));

//         final qs = await widget.firestore
//             .collection('artists')
//             .where(FieldPath.documentId, whereIn: chunk)
//             .get();

//         for (final doc in qs.docs) {
//           final data = doc.data();
//           final name = (data['name'] as String?)?.trim();
//           _artistNameCache[doc.id] =
//               (name != null && name.isNotEmpty) ? name : doc.id;
//         }

//         // nếu artistId nào không tồn tại doc -> fallback id
//         for (final id in chunk) {
//           _artistNameCache.putIfAbsent(id, () => id);
//         }
//       }
//     }

//     final resolved = ids.map((id) => _artistNameCache[id] ?? id).toList();
//     return resolved.join(', ');
//   }

//   @override
//   Widget build(BuildContext context) {
//     final tracks = widget.tracks;

//     return AlertDialog(
//       title: Text('Tracks (${tracks.length})'),
//       content: SizedBox(
//         width: 560,
//         child: ConstrainedBox(
//           constraints: const BoxConstraints(maxHeight: 520),
//           child: ListView.separated(
//             shrinkWrap: true,
//             itemCount: tracks.length,
//             separatorBuilder: (_, __) => const Divider(height: 16),
//             itemBuilder: (ctx, i) {
//               final t = tracks[i];

//               return FutureBuilder<String>(
//                 future: _resolveArtists(t),
//                 builder: (ctx, snap) {
//                   final artistsText = snap.data ??
//                       (snap.connectionState == ConnectionState.waiting
//                           ? 'Loading...'
//                           : '-');

//                   return _TrackRow(
//                     title: t.title,
//                     artistsText: artistsText,
//                     duration: t.duration,
//                     teaserStart: t.teaserStart,
//                     teaserDuration: t.teaserDuration,
//                     price: t.price,
//                     audioUrl: t.audioUrl,
//                   );
//                 },
//               );
//             },
//           ),
//         ),
//       ),
//       actions: [
//         TextButton(
//           onPressed: () => Navigator.of(context).pop(),
//           child: const Text('Close'),
//         ),
//       ],
//     );
//   }
// }

// class _TrackRow extends StatelessWidget {
//   const _TrackRow({
//     required this.title,
//     required this.artistsText,
//     required this.duration,
//     required this.teaserStart,
//     required this.teaserDuration,
//     required this.price,
//     required this.audioUrl,
//   });

//   final String title;
//   final String artistsText;
//   final int? duration;
//   final int? teaserStart;
//   final int? teaserDuration;
//   final int? price;
//   final String? audioUrl;

//   @override
//   Widget build(BuildContext context) {
//     final meta = [
//       if (duration != null) 'duration: ${duration}s',
//       'teaser: ${teaserStart ?? 0}-${(teaserStart ?? 0) + (teaserDuration ?? 30)}s',
//       if (price != null) 'price: $price',
//     ].join(' | ');

//     return Row(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Expanded(
//           child: Padding(
//             padding: const EdgeInsets.only(right: 8),
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   title,
//                   style: const TextStyle(
//                       fontSize: 16, fontWeight: FontWeight.w700),
//                 ),
//                 const SizedBox(height: 4),
//                 Text(
//                   artistsText.isEmpty ? '-' : artistsText,
//                   style: TextStyle(
//                     fontSize: 12,
//                     color: Theme.of(context)
//                         .colorScheme
//                         .onSurface
//                         .withOpacity(0.75),
//                   ),
//                 ),
//                 const SizedBox(height: 6),
//                 Text(
//                   meta,
//                   style: TextStyle(
//                     fontSize: 12,
//                     color: Theme.of(context)
//                         .colorScheme
//                         .onSurface
//                         .withOpacity(0.70),
//                   ),
//                 ),
//                 const SizedBox(height: 10),

//                 // ✅ audio bar
//                 if (audioUrl != null && audioUrl!.trim().isNotEmpty)
//                   SizedBox(
//                     width: 420,
//                     child: _AudioPlayerBar(url: audioUrl!.trim()),
//                   )
//                 else
//                   Text(
//                     'No audioUrl',
//                     style: TextStyle(
//                       fontSize: 12,
//                       color: Theme.of(context)
//                           .colorScheme
//                           .onSurface
//                           .withOpacity(0.55),
//                     ),
//                   ),
//               ],
//             ),
//           ),
//         ),

//         // ✅ copy audioUrl
//         IconButton(
//           tooltip: 'Copy audioUrl',
//           icon: const Icon(Icons.copy, size: 18),
//           onPressed: (audioUrl == null || audioUrl!.trim().isEmpty)
//               ? null
//               : () async {
//                   await Clipboard.setData(
//                       ClipboardData(text: audioUrl!.trim()));
//                   if (!context.mounted) return;
//                   ScaffoldMessenger.of(context).showSnackBar(
//                     const SnackBar(content: Text('Copied audioUrl')),
//                   );
//                 },
//         ),
//       ],
//     );
//   }
// }

// /// Web: dùng <audio controls>
// /// Non-web: hiển thị nút mở link (fallback đơn giản)
// class _AudioPlayerBar extends StatefulWidget {
//   const _AudioPlayerBar({required this.url});
//   final String url;

//   @override
//   State<_AudioPlayerBar> createState() => _AudioPlayerBarState();
// }

// class _AudioPlayerBarState extends State<_AudioPlayerBar> {
//   late final String _viewType;

//   @override
//   void initState() {
//     super.initState();

//     // viewType phải unique để tránh register trùng
//     _viewType =
//         'audio-${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 32)}';

//     if (kIsWeb) {
//       // ignore: undefined_prefixed_name
//       ui.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
//         final el = html.AudioElement()
//           ..src = widget.url
//           ..controls = true
//           ..preload = 'metadata'
//           ..style.width = '100%'
//           ..style.height = '32px';
//         return el;
//       });
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     if (!kIsWeb) {
//       return OutlinedButton.icon(
//         onPressed: () async {
//           await Clipboard.setData(ClipboardData(text: widget.url));
//           if (!context.mounted) return;
//           ScaffoldMessenger.of(context).showSnackBar(
//             const SnackBar(content: Text('Copied audioUrl (open in browser)')),
//           );
//         },
//         icon: const Icon(Icons.link),
//         label: const Text('Open audioUrl'),
//       );
//     }

//     return SizedBox(
//       height: 36,
//       child: ClipRRect(
//         borderRadius: BorderRadius.circular(8),
//         child: HtmlElementView(viewType: _viewType),
//       ),
//     );
//   }
// }
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dart:ui' as ui;
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

class TrackPreview {
  final String title;
  final String? audioUrl;
  final int? duration;
  final int? teaserStart;
  final int? teaserDuration;
  final int? price;

  final List<String>? artistNames;
  final List<String>? artistIds;

  TrackPreview({
    required this.title,
    this.audioUrl,
    this.duration,
    this.teaserStart,
    this.teaserDuration,
    this.price,
    this.artistNames,
    this.artistIds,
  });
}

/// ✅ dùng rootNavigator để tránh pop sai context / nested navigator
Future<void> showAlbumTracksDialog(
  BuildContext context, {
  required List<TrackPreview> tracks,
  FirebaseFirestore? firestore,
}) async {
  await showDialog(
    context: context,
    useRootNavigator: true,
    builder: (_) => _AlbumTracksDialog(
      tracks: tracks,
      firestore: firestore ?? FirebaseFirestore.instance,
    ),
  );
}

class _AlbumTracksDialog extends StatefulWidget {
  const _AlbumTracksDialog({
    required this.tracks,
    required this.firestore,
  });

  final List<TrackPreview> tracks;
  final FirebaseFirestore firestore;

  @override
  State<_AlbumTracksDialog> createState() => _AlbumTracksDialogState();
}

class _AlbumTracksDialogState extends State<_AlbumTracksDialog> {
  final Map<String, String> _artistNameCache = {}; // artistId -> name

  Future<String> _resolveArtists(TrackPreview t) async {
    final names =
        (t.artistNames ?? []).where((e) => e.trim().isNotEmpty).toList();
    if (names.isNotEmpty) return names.join(', ');

    final ids = (t.artistIds ?? []).where((e) => e.trim().isNotEmpty).toList();
    if (ids.isEmpty) return '-';

    final missing =
        ids.where((id) => !_artistNameCache.containsKey(id)).toList();
    if (missing.isNotEmpty) {
      const chunkSize = 10;
      for (var i = 0; i < missing.length; i += chunkSize) {
        final chunk = missing.sublist(i, min(i + chunkSize, missing.length));

        final qs = await widget.firestore
            .collection('artists')
            .where(FieldPath.documentId, whereIn: chunk)
            .get();

        for (final doc in qs.docs) {
          final data = doc.data();
          final name = (data['name'] as String?)?.trim();
          _artistNameCache[doc.id] =
              (name != null && name.isNotEmpty) ? name : doc.id;
        }

        for (final id in chunk) {
          _artistNameCache.putIfAbsent(id, () => id);
        }
      }
    }

    final resolved = ids.map((id) => _artistNameCache[id] ?? id).toList();
    return resolved.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final tracks = widget.tracks;

    return AlertDialog(
      title: Text('Tracks (${tracks.length})'),
      content: SizedBox(
        width: 720, // rộng hơn một chút cho audio bar
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 520),
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: tracks.length,
            separatorBuilder: (_, __) => const Divider(height: 18),
            itemBuilder: (ctx, i) {
              final t = tracks[i];

              return FutureBuilder<String>(
                future: _resolveArtists(t),
                builder: (ctx, snap) {
                  final artistsText = snap.data ??
                      (snap.connectionState == ConnectionState.waiting
                          ? 'Loading...'
                          : '-');

                  return _TrackRow(
                    title: t.title,
                    artistsText: artistsText,
                    duration: t.duration,
                    teaserStart: t.teaserStart,
                    teaserDuration: t.teaserDuration,
                    price: t.price,
                    audioUrl: t.audioUrl,
                  );
                },
              );
            },
          ),
        ),
      ),
      actions: [
        TextButton(
          // ✅ pop rootNavigator để chắc chắn đóng đúng dialog
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({
    required this.title,
    required this.artistsText,
    required this.duration,
    required this.teaserStart,
    required this.teaserDuration,
    required this.price,
    required this.audioUrl,
  });

  final String title;
  final String artistsText;
  final int? duration;
  final int? teaserStart;
  final int? teaserDuration;
  final int? price;
  final String? audioUrl;

  @override
  Widget build(BuildContext context) {
    final meta = [
      if (duration != null) 'duration: ${duration}s',
      'teaser: ${teaserStart ?? 0}-${(teaserStart ?? 0) + (teaserDuration ?? 30)}s',
      if (price != null) 'price: $price',
    ].join(' | ');

    final url = audioUrl?.trim() ?? '';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  artistsText.isEmpty ? '-' : artistsText,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(0.75),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  meta,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(0.70),
                  ),
                ),
                const SizedBox(height: 10),

                // ✅ audio controls (web)
                if (url.isNotEmpty)
                  SizedBox(
                    width:
                        double.infinity, // đừng cố định 420 nữa, tránh overflow
                    child: _AudioPlayerBar(url: url),
                  )
                else
                  Text(
                    'No audioUrl',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withOpacity(0.55),
                    ),
                  ),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: 'Copy audioUrl',
          icon: const Icon(Icons.copy, size: 18),
          onPressed: url.isEmpty
              ? null
              : () async {
                  await Clipboard.setData(ClipboardData(text: url));
                  // ✅ dialog có thể không có ScaffoldMessenger -> dùng maybeOf
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    const SnackBar(content: Text('Copied audioUrl')),
                  );
                },
        ),
      ],
    );
  }
}

class _AudioPlayerBar extends StatefulWidget {
  const _AudioPlayerBar({required this.url});
  final String url;

  @override
  State<_AudioPlayerBar> createState() => _AudioPlayerBarState();
}

class _AudioPlayerBarState extends State<_AudioPlayerBar> {
  late final String _viewType;

  @override
  void initState() {
    super.initState();

    // ✅ FIX RangeError: không dùng nextInt(1<<32) nữa (web bitshift gây max=0)
    // Chỉ cần unique string là đủ.
    final seed = DateTime.now().microsecondsSinceEpoch;
    final h = widget.url.hashCode.abs();
    _viewType = 'audio-$seed-$h';

    if (kIsWeb) {
      // ignore: undefined_prefixed_name
      ui.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
        final el = html.AudioElement()
          ..src = widget.url
          ..controls = true
          ..preload = 'metadata'
          ..style.width = '100%'
          ..style.height = '34px';
        return el;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) {
      return OutlinedButton.icon(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: widget.url));
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(content: Text('Copied audioUrl (open in browser)')),
          );
        },
        icon: const Icon(Icons.link),
        label: const Text('Open audioUrl'),
      );
    }

    return SizedBox(
      height: 38,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: HtmlElementView(viewType: _viewType),
      ),
    );
  }
}
