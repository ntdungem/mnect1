import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart' show Either;
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import 'package:mnect/common/helpers/artist_upload_cover.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/common/helpers/num_format.dart';
import 'package:mnect/common/helpers/play_queue_helper.dart';
import 'package:mnect/common/widgets/bottom_sheet/add_to_playlist_sheet.dart';
import 'package:mnect/common/widgets/bottom_sheet/song_option_sheet.dart';
import 'package:mnect/core/configs/theme/app_color.dart';
import 'package:mnect/data/sources/albums/albums_update_request_firebase_service.dart';
import 'package:mnect/data/sources/artist/artist_update_request_firebase_service.dart';
import 'package:mnect/data/sources/playlists/playlists_firebase_service.dart';
import 'package:mnect/data/sources/songs/song_update_request_firebase_service.dart';
import 'package:mnect/domain/entities/album/album.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/domain/repository/albums/albums.dart';
import 'package:mnect/domain/repository/songs/songs.dart';
import 'package:mnect/presentation/home/widget/album_detail.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';
import 'package:mnect/service_locator.dart';

class ArtistProfilePage extends StatefulWidget {
  const ArtistProfilePage({
    super.key,
    required this.artistId,
  });

  final String artistId;

  @override
  State<ArtistProfilePage> createState() => _ArtistProfilePageState();
}

class _ArtistProfilePageState extends State<ArtistProfilePage> {
  late Future<DocumentSnapshot<Map<String, dynamic>>> _artistFuture;
  late Future<Either> _topSongsFuture;
  late Future<Either> _albumsFuture;

  List<SongEntity> _topSongs = [];
  bool _showAllAlbums = false;
  bool _showFullBio = false;

  String? _currentUserId;
  bool _isFollowing = false;
  bool _followLoading = false;
  int? _overrideFollowers;

  bool _canManageArtist = false;

  @override
  void initState() {
    super.initState();
    _artistFuture = FirebaseFirestore.instance
        .collection('artists')
        .doc(widget.artistId)
        .get();

    _topSongsFuture = sl<SongsRepository>().getArtistTopSongs(widget.artistId);
    _albumsFuture =
        sl<AlbumsRepository>().getArtistAlbums(widget.artistId, limit: 30);

    _initFollowState();
    _initArtistOwner();
  }

  Future<void> _initArtistOwner() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('artists')
          .doc(widget.artistId)
          .get();

      final ownerUserId = doc.data()?['ownerUserId'] as String?;
      if (!mounted) return;

      setState(() {
        _canManageArtist = ownerUserId != null && ownerUserId == uid;
      });
    } catch (_) {}
  }

  Future<void> _initFollowState() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _currentUserId = user.uid;

    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      final data = userDoc.data();
      if (data == null) return;

      final followed = (data['followedArtistIds'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList();

      final isFollowing = followed.contains(widget.artistId);

      if (!mounted) return;
      setState(() {
        _isFollowing = isFollowing;
      });
    } catch (_) {}
  }

  Future<void> _toggleFollow() async {
    if (_currentUserId == null) return;
    if (_followLoading) return;

    setState(() => _followLoading = true);

    final userRef =
        FirebaseFirestore.instance.collection('users').doc(_currentUserId);
    final artistRef =
        FirebaseFirestore.instance.collection('artists').doc(widget.artistId);

    bool newIsFollowing = _isFollowing;
    int? newFollowers = _overrideFollowers;

    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final userSnap = await tx.get(userRef);
        final artistSnap = await tx.get(artistRef);

        final userData =
            (userSnap.data() as Map<String, dynamic>?) ?? <String, dynamic>{};

        final List<String> followed =
            (userData['followedArtistIds'] as List<dynamic>? ?? [])
                .map((e) => e.toString())
                .toList();

        final bool currentlyFollowing = followed.contains(widget.artistId);

        final int currentFollowers =
            (artistSnap.data()?['followers'] as num?)?.toInt() ?? 0;

        final baseFollowers = newFollowers ?? currentFollowers;

        if (currentlyFollowing) {
          tx.update(userRef, {
            'followedArtistIds':
                FieldValue.arrayRemove(<String>[widget.artistId]),
          });
          tx.update(artistRef, {'followers': FieldValue.increment(-1)});

          newIsFollowing = false;
          newFollowers = max(0, baseFollowers - 1);
        } else {
          tx.update(userRef, {
            'followedArtistIds':
                FieldValue.arrayUnion(<String>[widget.artistId]),
          });
          tx.update(artistRef, {'followers': FieldValue.increment(1)});

          newIsFollowing = true;
          newFollowers = baseFollowers + 1;
        }
      });

      if (!mounted) return;
      setState(() {
        _isFollowing = newIsFollowing;
        _overrideFollowers = newFollowers;
        _followLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _followLoading = false);
    }
  }

  Future<void> _handlePlayArtist() async {
    await playQueueFromPage(
      context: context,
      queue: _topSongs,
      initialIndex: 0,
      enableRadio: true,
      emptyMessage: 'Artist has no songs to play.',
    );
  }

  Future<void> _requestDeleteSong(SongEntity song) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('Request delete song?'),
        content:
            Text('Song: "${song.title}"\nThis will require admin approval.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dctx, true),
            child: const Text('Request'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await sl<SongUpdateRequestFirebaseService>().requestDeleteSong(
        artistId: widget.artistId,
        songId: song.id,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Delete request submitted (pending)')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Request failed: $e')),
      );
    }
  }

  Future<void> _requestDeleteAlbum(AlbumEntity album) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('Request delete album?'),
        content: Text(
          'Album: "${album.title}"\nThis will require admin approval.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dctx, true),
            child: const Text('Request'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      // ✅ AlbumEntity phải có id, nếu bạn đang dùng album.albumId thì đổi ở đây
      await sl<AlbumUpdateRequestFirebaseService>().requestDeleteAlbum(
        artistId: widget.artistId,
        targetAlbumId: album.id,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Delete album request submitted (pending)')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Request failed: $e')),
      );
    }
  }

  Future<void> _openUploadSongSheet({required String artistId}) async {
    final rootContext = context;
    final theme = Theme.of(rootContext);
    final isDark = rootContext.isDarkMode;

    final titleCtrl = TextEditingController();
    final priceCtrl = TextEditingController();

    PlatformFile? audio;
    PlatformFile? cover;
    bool submitting = false;

    await showModalBottomSheet(
      context: rootContext,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF151515) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            Future<void> pickAudio() async {
              final res = await FilePicker.platform.pickFiles(
                type: FileType.custom,
                allowedExtensions: ['mp3', 'm4a', 'wav'],
                withData: true,
              );
              if (res == null || res.files.isEmpty) return;
              setSheetState(() => audio = res.files.first);
            }

            Future<void> pickCover() async {
              final res = await FilePicker.platform.pickFiles(
                type: FileType.image,
                withData: true,
              );
              if (res == null || res.files.isEmpty) return;
              setSheetState(() => cover = res.files.first);
            }

            Future<void> submit() async {
              final title = titleCtrl.text.trim();
              final price = int.tryParse(priceCtrl.text.trim());

              if (title.isEmpty) {
                ScaffoldMessenger.of(rootContext).showSnackBar(
                  const SnackBar(content: Text('Please enter song title')),
                );
                return;
              }
              if (audio == null) {
                ScaffoldMessenger.of(rootContext).showSnackBar(
                  const SnackBar(content: Text('Please pick an audio file')),
                );
                return;
              }
              if (submitting) return;

              setSheetState(() => submitting = true);

              try {
                await sl<SongUpdateRequestFirebaseService>().createSongRequest(
                  artistId: artistId,
                  title: title,
                  audioFile: audio!,
                  coverFile: cover,
                  price: price,
                );

                if (sheetCtx.mounted) Navigator.pop(sheetCtx);

                if (!mounted) return;
                ScaffoldMessenger.of(rootContext).showSnackBar(
                  const SnackBar(
                      content: Text('Song request submitted (pending)')),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(rootContext).showSnackBar(
                  SnackBar(content: Text('Upload failed: $e')),
                );
              } finally {
                if (ctx.mounted) setSheetState(() => submitting = false);
              }
            }

            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;

            return Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  Text(
                    'Upload new song (request)',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleCtrl,
                    enabled: !submitting,
                    decoration: const InputDecoration(labelText: 'Song title'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: priceCtrl,
                    enabled: !submitting,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Price (optional)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: submitting ? null : pickAudio,
                          icon: const Icon(Icons.audiotrack),
                          label: Text(audio?.name ?? 'Pick audio'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: submitting ? null : pickCover,
                          icon: const Icon(Icons.image_outlined),
                          label: Text(cover?.name ?? 'Pick cover'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: submitting ? null : submit,
                      child: submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Submit request'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  List<_ArtistPick> _ensureOwnerAndDedupeById({
    required String ownerId,
    required String ownerName,
    required List<_ArtistPick> picked,
  }) {
    final map = <String, _ArtistPick>{};

    // ✅ luôn có owner, và owner chỉ 1 lần
    map[ownerId] = _ArtistPick(id: ownerId, name: ownerName);

    // ✅ dedupe theo id
    for (final a in picked) {
      final id = a.id.trim();
      if (id.isEmpty) continue;
      map[id] = a;
    }

    return map.values.toList();
  }


  // ✅ NEW: Upload Album request (title + cover + multiple audio)
  // Future<void> _openUploadAlbumSheet({required String artistId}) async {
  Future<void> _openUploadAlbumSheet({
    required String artistId,
    required String ownerArtistName,
  }) async {
    final rootContext = context;
    final theme = Theme.of(rootContext);
    final isDark = rootContext.isDarkMode;

    final albumTitleCtrl = TextEditingController();

    PlatformFile? cover;

    // ✅ album artists: mặc định có owner
    // List<_ArtistPick> albumArtists = [
    //   _ArtistPick(id: artistId, name: ownerArtistName),
    // ];
    final owner = _ArtistPick(id: artistId, name: ownerArtistName);

// ✅ album artists dùng map để không trùng
    LinkedHashMap<String, _ArtistPick> albumArtists =
        LinkedHashMap.of({owner.id: owner});

    final List<_TrackDraft> tracks = [];
    bool submitting = false;

    String _defaultTitleFromFile(String name) {
      final dot = name.lastIndexOf('.');
      return dot > 0 ? name.substring(0, dot) : name;
    }

    Future<void> pickCover(StateSetter setSheetState) async {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
      if (res == null || res.files.isEmpty) return;
      setSheetState(() => cover = res.files.first);
    }

    Future<void> pickTracks(StateSetter setSheetState) async {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mp3', 'm4a', 'wav'],
        allowMultiple: true,
        withData: true,
      );
      if (res == null || res.files.isEmpty) return;
      final owner = _ArtistPick(id: artistId, name: ownerArtistName);

      for (final f in res.files) {
        tracks.add(
          _TrackDraft(
            audio: f,
            titleCtrl:
                TextEditingController(text: _defaultTitleFromFile(f.name)),
            // ✅ mỗi track mặc định có owner
            // artists: [_ArtistPick(id: artistId, name: ownerArtistName)],
            owner: owner,
          ),
        );
      }
      setSheetState(() {});
    }

    // Future<void> editAlbumArtists(StateSetter setSheetState) async {
    //   final picked = await _showArtistPickerDialog(
    //     rootContext,
    //     title: 'Select album artists',
    //     initialSelected: albumArtists,
    //     ownerArtistId: artistId,
    //   );
    //   if (picked == null) return;

    //   // đảm bảo owner luôn có
    //   final ensured = <_ArtistPick>{
    //     _ArtistPick(id: artistId, name: ownerArtistName),
    //     ...picked,
    //   }.toList();

    //   setSheetState(() => albumArtists = ensured);
    // }
    Future<void> editAlbumArtists(StateSetter setSheetState) async {
      final picked = await _showArtistPickerDialog(
        rootContext,
        title: 'Select album artists',
        // initialSelected: albumArtists,
        initialSelected: albumArtists.values.toList(),
        ownerArtistId: artistId,
      );
      if (picked == null) return;

      final ensured = _ensureOwnerAndDedupeById(
        ownerId: artistId,
        ownerName: ownerArtistName,
        picked: picked,
      );

      // setSheetState(() => albumArtists = ensured);
      setSheetState(() {
        albumArtists = _ensureOwnerArtistsMap(owner: owner, picked: picked);
      });
    }


    // Future<void> editTrackArtists(StateSetter setSheetState, int index) async {
    //   final picked = await _showArtistPickerDialog(
    //     rootContext,
    //     title: 'Select artists for track #${index + 1}',
    //     initialSelected: tracks[index].artists,
    //     ownerArtistId: artistId,
    //   );
    //   if (picked == null) return;

    //   final ensured = <_ArtistPick>{
    //     _ArtistPick(id: artistId, name: ownerArtistName),
    //     ...picked,
    //   }.toList();

    //   setSheetState(() => tracks[index].artists = ensured);
    // }
    // Future<void> editTrackArtists(StateSetter setSheetState, int index) async {
    //   final picked = await _showArtistPickerDialog(
    //     rootContext,
    //     title: 'Select artists for track #${index + 1}',
    //     // initialSelected: tracks[index].artists,
    //     initialSelected: tracks[index].artists.values.toList(), // ✅ đổi chỗ này
    //     ownerArtistId: artistId,
    //   );
    //   if (picked == null) return;

    //   final ensured = _ensureOwnerAndDedupeById(
    //     ownerId: artistId,
    //     ownerName: ownerArtistName,
    //     picked: picked,
    //   );

    //   // setSheetState(() => tracks[index].artists = ensured);
    //   setSheetState(() {
    //     tracks[index].artists
    //       ..clear()
    //       ..addAll(ensured as Map<String, _ArtistPick>);
    //   });
    // }
    Future<void> editTrackArtists(StateSetter setSheetState, int index) async {
      final picked = await _showArtistPickerDialog(
        rootContext,
        title: 'Select artists for track #${index + 1}',
        initialSelected: tracks[index].artists.values.toList(), // ✅ map -> list
        ownerArtistId: artistId,
      );
      if (picked == null) return;

      final owner = _ArtistPick(id: artistId, name: ownerArtistName);

      setSheetState(() {
        tracks[index].artists =
            _ensureOwnerArtistsMap(owner: owner, picked: picked);
      });
    }



    Future<void> submit(
        StateSetter setSheetState, BuildContext sheetCtx) async {
      final albumTitle = albumTitleCtrl.text.trim();

      if (albumTitle.isEmpty) {
        ScaffoldMessenger.of(rootContext).showSnackBar(
          const SnackBar(content: Text('Please enter album title')),
        );
        return;
      }
      if (cover == null) {
        ScaffoldMessenger.of(rootContext).showSnackBar(
          const SnackBar(content: Text('Please pick album cover')),
        );
        return;
      }
      if (tracks.isEmpty) {
        ScaffoldMessenger.of(rootContext).showSnackBar(
          const SnackBar(content: Text('Please add at least 1 track audio')),
        );
        return;
      }
      for (final t in tracks) {
        if (t.titleCtrl.text.trim().isEmpty) {
          ScaffoldMessenger.of(rootContext).showSnackBar(
            const SnackBar(content: Text('A track title is empty')),
          );
          return;
        }
        // ✅ track must have at least owner (đã đảm bảo), nhưng check cho chắc
        if (t.artists.isEmpty) {
          ScaffoldMessenger.of(rootContext).showSnackBar(
            const SnackBar(content: Text('A track has no artist selected')),
          );
          return;
        }
      }

      if (submitting) return;
      setSheetState(() => submitting = true);

      try {
        final inputs = tracks.map((t) {
          final artistIds = t.artists.values.map((e) => e.id).toSet().toList();

          return AlbumTrackInput(
            title: t.titleCtrl.text.trim(),
            audioFile: t.audio,
            artistIds: artistIds,
            durationOverrideSeconds: null,
          );
        }).toList();
        // final inputs = tracks
        //     .map(
        //       (t) => AlbumTrackInput(
        //         title: t.titleCtrl.text.trim(),
        //         audioFile: t.audio,
        //         // ✅ gửi list id
        //         artistIds: t.artists.map((e) => e.id).toSet().toList(),
        //         // duration auto đo trong service
        //         durationOverrideSeconds: null,
        //       ),
        //     )
        //     .toList();

        await sl<AlbumUpdateRequestFirebaseService>().createAlbumRequest(
          artistId: artistId,
          title: albumTitle,
          coverFile: cover!,
          tracks: inputs,
          // ✅ album artists ids
          // albumArtistIds: albumArtists.map((e) => e.id).toSet().toList(),
          albumArtistIds: albumArtists.values.map((e) => e.id).toSet().toList(),
          releaseDate: DateTime.now(),
        );

        if (sheetCtx.mounted) Navigator.pop(sheetCtx); // ✅ pop đúng context
        if (!rootContext.mounted) return;

        ScaffoldMessenger.of(rootContext).showSnackBar(
          const SnackBar(content: Text('Album request submitted (pending)')),
        );
      } catch (e) {
        if (!rootContext.mounted) return;
        ScaffoldMessenger.of(rootContext).showSnackBar(
          SnackBar(content: Text('Upload failed: $e')),
        );
      } finally {
        if (rootContext.mounted) setSheetState(() => submitting = false);
      }
    }

    await showModalBottomSheet(
      context: rootContext,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF151515) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;

            Widget coverPreview() {
              if (cover == null) {
                return Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.white12,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.image_outlined),
                );
              }
              if (cover!.bytes != null) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    cover!.bytes!,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                  ),
                );
              }
              if (cover!.path != null) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.file(
                    File(cover!.path!),
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                  ),
                );
              }
              return const SizedBox(width: 64, height: 64);
            }
            Widget artistsChips(
              LinkedHashMap<String, _ArtistPick> map, {
              required String ownerId,
              required bool submitting,
              required StateSetter setSheetState,
            }) {
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: map.values.map((a) {
                  final isOwner = a.id == ownerId;
                  return Chip(
                    label: Text(isOwner ? '${a.name} (owner)' : a.name),
                    onDeleted: (submitting || isOwner)
                        ? null
                        : () => setSheetState(
                            () => map.remove(a.id)), // ✅ remove theo id
                  );
                }).toList(),
              );
            }


            // Widget artistsChips(LinkedHashMap<String, _ArtistPick> map) {
            //   return Wrap(
            //     spacing: 8,
            //     runSpacing: 8,
            //     children: map.values.map((a) {
            //       final isOwner = a.id == artistId;
            //       return Chip(
            //         label: Text(isOwner ? '${a.name} (owner)' : a.name),
            //         onDeleted: submitting || isOwner
            //             ? null
            //             : () => setSheetState(() => map.remove(a.id)),
            //             // : () {
            //             //     setSheetState(() {
            //             //       list.removeWhere((x) => x.id == a.id);
            //             //     });
            //             //   },
            //       );
            //     }).toList(),
            //   );
            // }

            return Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    Text(
                      'Upload new album (request)',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: albumTitleCtrl,
                      enabled: !submitting,
                      decoration:
                          const InputDecoration(labelText: 'Album title'),
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        coverPreview(),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: submitting
                                ? null
                                : () => pickCover(setSheetState),
                            icon: const Icon(Icons.image_outlined),
                            label: Text(cover?.name ?? 'Pick album cover'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // ✅ Album artists
                    Row(
                      children: [
                        Text(
                          'Album artists',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: submitting
                              ? null
                              : () => editAlbumArtists(setSheetState),
                          icon: const Icon(Icons.manage_accounts_outlined,
                              size: 18),
                          label: const Text('Select'),
                        ),
                      ],
                    ),
                    // artistsChips(tracks[index].artists),
                    artistsChips(
                      albumArtists,
                      ownerId: artistId,
                      submitting: submitting,
                      setSheetState: setSheetState,
                    ),

                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: submitting
                                ? null
                                : () => pickTracks(setSheetState),
                            icon: const Icon(Icons.library_music_outlined),
                            label: Text(tracks.isEmpty
                                ? 'Add tracks audio'
                                : 'Add more (${tracks.length})'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (tracks.isNotEmpty)
                      Container(
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white10 : Colors.black12,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            for (int i = 0; i < tracks.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        SizedBox(
                                          width: 22,
                                          child: Text('${i + 1}.',
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w700)),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: TextField(
                                            controller: tracks[i].titleCtrl,
                                            enabled: !submitting,
                                            decoration: const InputDecoration(
                                              isDense: true,
                                              labelText: 'Track title',
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        IconButton(
                                          tooltip: 'Select artists',
                                          onPressed: submitting
                                              ? null
                                              : () => editTrackArtists(
                                                  setSheetState, i),
                                          icon: const Icon(Icons.person_search),
                                        ),
                                        IconButton(
                                          tooltip: 'Remove track',
                                          onPressed: submitting
                                              ? null
                                              : () {
                                                  tracks[i].titleCtrl.dispose();
                                                  tracks.removeAt(i);
                                                  setSheetState(() {});
                                                },
                                          icon: const Icon(Icons.close),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      // child: artistsChips(tracks[i].artists),
                                      child: artistsChips(
                                        tracks[i].artists,
                                        ownerId: artistId,
                                        submitting: submitting,
                                        setSheetState: setSheetState,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Audio will be uploaded and duration will be auto-detected.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color:
                                      isDark ? Colors.white70 : Colors.black54,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: submitting
                            ? null
                            : () => submit(setSheetState, sheetCtx),
                        child: submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Submit album request'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
  //   final rootContext = context;
  //   final theme = Theme.of(rootContext);
  //   final isDark = rootContext.isDarkMode;

  //   final albumTitleCtrl = TextEditingController();

  //   PlatformFile? cover;
  //   final List<_TrackDraft> tracks = [];

  //   bool submitting = false;

  //   String _defaultTitleFromFile(String name) {
  //     final dot = name.lastIndexOf('.');
  //     return dot > 0 ? name.substring(0, dot) : name;
  //   }

  //   Future<void> pickCover(StateSetter setSheetState) async {
  //     final res = await FilePicker.platform.pickFiles(
  //       type: FileType.image,
  //       withData: true,
  //     );
  //     if (res == null || res.files.isEmpty) return;
  //     setSheetState(() => cover = res.files.first);
  //   }

  //   Future<void> pickTracks(StateSetter setSheetState) async {
  //     final res = await FilePicker.platform.pickFiles(
  //       type: FileType.custom,
  //       allowedExtensions: ['mp3', 'm4a', 'wav'],
  //       allowMultiple: true,
  //       withData: true,
  //     );
  //     if (res == null || res.files.isEmpty) return;

  //     for (final f in res.files) {
  //       tracks.add(
  //         _TrackDraft(
  //           audio: f,
  //           titleCtrl:
  //               TextEditingController(text: _defaultTitleFromFile(f.name)),
  //         ),
  //       );
  //     }
  //     setSheetState(() {});
  //   }

  //   Future<void> submit(StateSetter setSheetState) async {
  //     final albumTitle = albumTitleCtrl.text.trim();
  //     if (albumTitle.isEmpty) {
  //       ScaffoldMessenger.of(rootContext).showSnackBar(
  //         const SnackBar(content: Text('Please enter album title')),
  //       );
  //       return;
  //     }
  //     if (cover == null) {
  //       ScaffoldMessenger.of(rootContext).showSnackBar(
  //         const SnackBar(content: Text('Please pick album cover')),
  //       );
  //       return;
  //     }
  //     if (tracks.isEmpty) {
  //       ScaffoldMessenger.of(rootContext).showSnackBar(
  //         const SnackBar(content: Text('Please add at least 1 track audio')),
  //       );
  //       return;
  //     }
  //     for (final t in tracks) {
  //       if (t.titleCtrl.text.trim().isEmpty) {
  //         ScaffoldMessenger.of(rootContext).showSnackBar(
  //           const SnackBar(content: Text('A track title is empty')),
  //         );
  //         return;
  //       }
  //     }

  //     if (submitting) return;
  //     setSheetState(() => submitting = true);

  //     try {
  //       final inputs = tracks
  //           .map(
  //             (t) => AlbumTrackInput(
  //               title: t.titleCtrl.text.trim(),
  //               audioFile: t.audio,
  //               // duration auto đo trong service bằng setUrl(audioUrl)
  //               durationOverrideSeconds: null,
  //             ),
  //           )
  //           .toList();

  //       await sl<AlbumUpdateRequestFirebaseService>().createAlbumRequest(
  //         artistId: artistId,
  //         title: albumTitle,
  //         coverFile: cover!,
  //         tracks: inputs,
  //         releaseDate: DateTime.now(), // auto
  //       );

  //       if (!mounted) return;
  //       Navigator.pop(rootContext);
  //       ScaffoldMessenger.of(rootContext).showSnackBar(
  //         const SnackBar(content: Text('Album request submitted (pending)')),
  //       );
  //     } catch (e) {
  //       if (!mounted) return;
  //       ScaffoldMessenger.of(rootContext).showSnackBar(
  //         SnackBar(content: Text('Upload failed: $e')),
  //       );
  //     } finally {
  //       if (mounted) setSheetState(() => submitting = false);
  //     }
  //   }

  //   await showModalBottomSheet(
  //     context: rootContext,
  //     isScrollControlled: true,
  //     backgroundColor: isDark ? const Color(0xFF151515) : Colors.white,
  //     shape: const RoundedRectangleBorder(
  //       borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  //     ),
  //     builder: (sheetCtx) {
  //       return StatefulBuilder(
  //         builder: (ctx, setSheetState) {
  //           final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;

  //           Widget coverPreview() {
  //             if (cover == null) {
  //               return Container(
  //                 width: 64,
  //                 height: 64,
  //                 decoration: BoxDecoration(
  //                   color: Colors.white12,
  //                   borderRadius: BorderRadius.circular(10),
  //                 ),
  //                 alignment: Alignment.center,
  //                 child: const Icon(Icons.image_outlined),
  //               );
  //             }
  //             if (cover!.bytes != null) {
  //               return ClipRRect(
  //                 borderRadius: BorderRadius.circular(10),
  //                 child: Image.memory(
  //                   cover!.bytes!,
  //                   width: 64,
  //                   height: 64,
  //                   fit: BoxFit.cover,
  //                 ),
  //               );
  //             }
  //             if (cover!.path != null) {
  //               return ClipRRect(
  //                 borderRadius: BorderRadius.circular(10),
  //                 child: Image.file(
  //                   File(cover!.path!),
  //                   width: 64,
  //                   height: 64,
  //                   fit: BoxFit.cover,
  //                 ),
  //               );
  //             }
  //             return const SizedBox(width: 64, height: 64);
  //           }

  //           return Padding(
  //             padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
  //             child: Column(
  //               mainAxisSize: MainAxisSize.min,
  //               crossAxisAlignment: CrossAxisAlignment.start,
  //               children: [
  //                 Center(
  //                   child: Container(
  //                     width: 40,
  //                     height: 4,
  //                     margin: const EdgeInsets.only(bottom: 12),
  //                     decoration: BoxDecoration(
  //                       color: Colors.white24,
  //                       borderRadius: BorderRadius.circular(999),
  //                     ),
  //                   ),
  //                 ),
  //                 Text(
  //                   'Upload new album (request)',
  //                   style: theme.textTheme.titleMedium?.copyWith(
  //                     fontWeight: FontWeight.bold,
  //                   ),
  //                 ),
  //                 const SizedBox(height: 12),
  //                 TextField(
  //                   controller: albumTitleCtrl,
  //                   enabled: !submitting,
  //                   decoration: const InputDecoration(
  //                     labelText: 'Album title',
  //                   ),
  //                 ),
  //                 const SizedBox(height: 12),
  //                 Row(
  //                   children: [
  //                     coverPreview(),
  //                     const SizedBox(width: 12),
  //                     Expanded(
  //                       child: OutlinedButton.icon(
  //                         onPressed: submitting
  //                             ? null
  //                             : () => pickCover(setSheetState),
  //                         icon: const Icon(Icons.image_outlined),
  //                         label: Text(cover?.name ?? 'Pick album cover'),
  //                       ),
  //                     ),
  //                   ],
  //                 ),
  //                 const SizedBox(height: 12),
  //                 Row(
  //                   children: [
  //                     Expanded(
  //                       child: OutlinedButton.icon(
  //                         onPressed: submitting
  //                             ? null
  //                             : () => pickTracks(setSheetState),
  //                         icon: const Icon(Icons.library_music_outlined),
  //                         label: Text(tracks.isEmpty
  //                             ? 'Add tracks audio'
  //                             : 'Add more (${tracks.length})'),
  //                       ),
  //                     ),
  //                   ],
  //                 ),
  //                 const SizedBox(height: 12),
  //                 if (tracks.isNotEmpty)
  //                   Container(
  //                     decoration: BoxDecoration(
  //                       color: isDark ? Colors.white10 : Colors.black12,
  //                       borderRadius: BorderRadius.circular(16),
  //                     ),
  //                     padding: const EdgeInsets.all(12),
  //                     child: Column(
  //                       children: [
  //                         for (int i = 0; i < tracks.length; i++)
  //                           Padding(
  //                             padding: const EdgeInsets.only(bottom: 10),
  //                             child: Row(
  //                               children: [
  //                                 SizedBox(
  //                                   width: 22,
  //                                   child: Text('${i + 1}.',
  //                                       style: const TextStyle(
  //                                           fontWeight: FontWeight.w700)),
  //                                 ),
  //                                 const SizedBox(width: 8),
  //                                 Expanded(
  //                                   child: TextField(
  //                                     controller: tracks[i].titleCtrl,
  //                                     enabled: !submitting,
  //                                     decoration: const InputDecoration(
  //                                       isDense: true,
  //                                       labelText: 'Track title',
  //                                     ),
  //                                   ),
  //                                 ),
  //                                 const SizedBox(width: 10),
  //                                 IconButton(
  //                                   tooltip: 'Remove track',
  //                                   onPressed: submitting
  //                                       ? null
  //                                       : () {
  //                                           tracks[i].titleCtrl.dispose();
  //                                           tracks.removeAt(i);
  //                                           setSheetState(() {});
  //                                         },
  //                                   icon: const Icon(Icons.close),
  //                                 ),
  //                               ],
  //                             ),
  //                           ),
  //                         Align(
  //                           alignment: Alignment.centerLeft,
  //                           child: Text(
  //                             'Audio will be uploaded and duration will be auto-detected.',
  //                             style: TextStyle(
  //                               fontSize: 12,
  //                               color: isDark ? Colors.white70 : Colors.black54,
  //                             ),
  //                           ),
  //                         ),
  //                       ],
  //                     ),
  //                   ),
  //                 const SizedBox(height: 12),
  //                 SizedBox(
  //                   width: double.infinity,
  //                   child: FilledButton(
  //                     onPressed:
  //                         submitting ? null : () => submit(setSheetState),
  //                     child: submitting
  //                         ? const SizedBox(
  //                             width: 18,
  //                             height: 18,
  //                             child: CircularProgressIndicator(strokeWidth: 2),
  //                           )
  //                         : const Text('Submit album request'),
  //                   ),
  //                 ),
  //               ],
  //             ),
  //           );
  //         },
  //       );
  //     },
  //   );
  // }

  Future<void> _openArtistEditSheet({
    required String artistId,
    required String initialName,
    required String initialBio,
    required String initialCoverUrl,
  }) async {
    final rootContext = context;
    final theme = Theme.of(rootContext);
    final isDark = theme.brightness == Brightness.dark;

    final nameCtrl = TextEditingController(text: initialName);
    final bioCtrl = TextEditingController(text: initialBio);

    File? pickedCover;
    bool loading = false;

    await showModalBottomSheet(
      context: rootContext,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF151515) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;

            Future<void> pickCover() async {
              final picker = ImagePicker();
              final x = await picker.pickImage(
                source: ImageSource.gallery,
                imageQuality: 85,
              );
              if (x == null) return;
              setSheetState(() => pickedCover = File(x.path));
            }

            Future<void> submit() async {
              final newName = nameCtrl.text.trim();
              final newBio = bioCtrl.text.trim();

              final nameChanged = newName.isNotEmpty && newName != initialName;
              final bioChanged = newBio != initialBio;
              final coverChanged = pickedCover != null;

              if (!nameChanged && !bioChanged && !coverChanged) {
                if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                if (!mounted) return;
                ScaffoldMessenger.of(rootContext).showSnackBar(
                  const SnackBar(content: Text('No changes to submit')),
                );
                return;
              }

              setSheetState(() => loading = true);

              try {
                String? newCoverUrl;
                if (coverChanged) {
                  newCoverUrl = await uploadArtistCover(
                    artistId: artistId,
                    file: pickedCover!,
                  );
                }

                final service = sl<ArtistUpdateRequestFirebaseService>();
                final result = await service.submitArtistUpdateRequest(
                  artistId: artistId,
                  newName: nameChanged ? newName : null,
                  newBio: bioChanged ? newBio : null,
                  newCoverUrl: newCoverUrl,
                );

                if (!mounted) return;

                result.fold(
                  (err) {
                    if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    ScaffoldMessenger.of(rootContext).showSnackBar(
                      SnackBar(content: Text(err.toString())),
                    );
                  },
                  (_) {
                    if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    ScaffoldMessenger.of(rootContext).showSnackBar(
                      const SnackBar(
                        content: Text('Submitted. Waiting for admin approval.'),
                      ),
                    );
                  },
                );
              } catch (e) {
                if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                if (!mounted) return;
                ScaffoldMessenger.of(rootContext).showSnackBar(
                  SnackBar(content: Text('Submit failed: $e')),
                );
              } finally {
                if (sheetCtx.mounted) setSheetState(() => loading = false);
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  Text(
                    'Edit artist profile',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 64,
                          height: 64,
                          child: pickedCover != null
                              ? Image.file(pickedCover!, fit: BoxFit.cover)
                              : (initialCoverUrl.isNotEmpty
                                  ? Image.network(initialCoverUrl,
                                      fit: BoxFit.cover)
                                  : Container(color: const Color(0xFF2A2A2A))),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: loading ? null : pickCover,
                          icon: const Icon(Icons.image_outlined),
                          label: const Text('Change cover'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    enabled: !loading,
                    decoration: const InputDecoration(
                      labelText: 'Artist name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: bioCtrl,
                    enabled: !loading,
                    minLines: 3,
                    maxLines: 7,
                    decoration: const InputDecoration(
                      labelText: 'Bio',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed:
                              loading ? null : () => Navigator.pop(sheetCtx),
                          child: const Text('Cancel'),
                        ),
                      ),
                      Expanded(
                        child: FilledButton(
                          onPressed: loading ? null : submit,
                          child: loading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text('Submit for review'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              future: _artistFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SizedBox(
                    height: 360,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                if (!snapshot.hasData || !snapshot.data!.exists) {
                  return const SizedBox(
                    height: 360,
                    child: Center(
                      child: Text('Artist not found',
                          style: TextStyle(color: Colors.redAccent)),
                    ),
                  );
                }

                final data = snapshot.data!.data()!;
                final name = data['name'] as String? ?? '';
                final coverUrl = data['coversUrl'] as String? ?? '';
                final bio = data['bio'] as String? ?? '';
                final followers = (data['followers'] as num?)?.toInt() ?? 0;

                final effectiveFollowers = _overrideFollowers ?? followers;
                final followersText =
                    '${formatDecimalInt(effectiveFollowers)} followers';

                return _ArtistHeader(
                  name: name,
                  coverUrl: coverUrl,
                  followersText: followersText,
                  isFollowing: _isFollowing,
                  isFollowLoading: _followLoading,
                  onToggleFollow: _toggleFollow,
                  onPlayPressed: _handlePlayArtist,

                  canManage: _canManageArtist,
                  onEdit: () => _openArtistEditSheet(
                    artistId: widget.artistId,
                    initialName: name,
                    initialBio: bio,
                    initialCoverUrl: coverUrl,
                  ),
                  onUploadSong: () =>
                      _openUploadSongSheet(artistId: widget.artistId),
                  onUploadAlbum: () => _openUploadAlbumSheet(
                    artistId: widget.artistId,
                    ownerArtistName: name,
                  ),
                  // onUploadAlbum: () =>
                  //     _openUploadAlbumSheet(artistId: widget.artistId), // ✅ NEW
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: FutureBuilder<Either>(
              future: _topSongsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                if (!snapshot.hasData) return const SizedBox.shrink();

                final result = snapshot.data!;
                return result.fold(
                  (error) => Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(error.toString(),
                        style: const TextStyle(color: Colors.redAccent)),
                  ),
                  (data) {
                    final songs = (data as List<SongEntity>);
                    if (songs.isEmpty) return const SizedBox.shrink();

                    _topSongs = songs;

                    return TopSongsSection(
                      songs: songs,
                      canManageArtist: _canManageArtist,
                      onRequestDelete: _requestDeleteSong,
                    );
                  },
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: FutureBuilder<Either>(
              future: _albumsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                if (!snapshot.hasData) return const SizedBox.shrink();

                final result = snapshot.data!;
                return result.fold(
                  (error) => Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(error.toString(),
                        style: const TextStyle(color: Colors.redAccent)),
                  ),
                  (data) {
                    final albums = data as List<AlbumEntity>;
                    if (albums.isEmpty) return const SizedBox.shrink();

                    return ArtistAlbumsSection(
                      albums: albums,
                      showAll: _showAllAlbums,
                      onToggleShowAll: () =>
                          setState(() => _showAllAlbums = !_showAllAlbums),
                      canManageArtist: _canManageArtist,
                      onRequestDeleteAlbum: _requestDeleteAlbum,
                    );
                  },
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              future: _artistFuture,
              builder: (context, snapshot) {
                if (!snapshot.hasData || !snapshot.data!.exists)
                  return const SizedBox.shrink();

                final data = snapshot.data!.data()!;
                final name = data['name'] as String? ?? '';
                final coverUrl = data['coversUrl'] as String? ?? '';
                final followers = (data['followers'] as num?)?.toInt() ?? 0;
                final bio = data['bio'] as String? ?? '';

                if (bio.isEmpty) return const SizedBox.shrink();

                final effectiveFollowers = _overrideFollowers ?? followers;
                final followersText =
                    '${formatDecimalInt(effectiveFollowers)} followers';

                return ArtistBioSection(
                  name: name,
                  coverUrl: coverUrl,
                  followersText: followersText,
                  bio: bio,
                  showFullBio: _showFullBio,
                  onToggleFullBio: () =>
                      setState(() => _showFullBio = !_showFullBio),
                  isFollowing: _isFollowing,
                  isFollowLoading: _followLoading,
                  onToggleFollow: _toggleFollow,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// class _TrackDraft {
//   final PlatformFile audio;
//   final TextEditingController titleCtrl;

//   _TrackDraft({
//     required this.audio,
//     required this.titleCtrl,
//   });
// }
class _TrackDraft {
  final PlatformFile audio;
  final TextEditingController titleCtrl;

  // ✅ NEW: artists (id + name) cho track
  // List<_ArtistPick> artists;
  LinkedHashMap<String, _ArtistPick> artists;

  _TrackDraft({
    required this.audio,
    required this.titleCtrl,
    // required this.artists,
    required _ArtistPick owner,
  }): artists = LinkedHashMap<String, _ArtistPick>.of(
          <String, _ArtistPick>{ owner.id: owner }, // ✅ ép type rõ ràng
        );
}

// LinkedHashMap<String, _ArtistPick> _ensureOwnerAndDedupeMap({
//   required String ownerId,
//   required String ownerName,
//   required List<_ArtistPick> picked,
// }) {
//   final map = LinkedHashMap<String, _ArtistPick>();

//   // owner luôn ở đầu
//   map[ownerId] = _ArtistPick(id: ownerId, name: ownerName);

//   for (final a in picked) {
//     final id = a.id.trim();
//     if (id.isEmpty) continue;
//     map[id] = a; // ✅ dedupe theo id
//   }

//   return map;
// }
LinkedHashMap<String, _ArtistPick> _ensureOwnerArtistsMap({
  required _ArtistPick owner,
  required Iterable<_ArtistPick> picked,
}) {
  final map = LinkedHashMap<String, _ArtistPick>();
  map[owner.id] = owner;

  for (final a in picked) {
    final id = a.id.trim();
    if (id.isEmpty) continue;
    map[id] = a; // overwrite theo id => không bao giờ bị trùng
  }
  return map;
}



class _ArtistHeader extends StatelessWidget {
  const _ArtistHeader({
    required this.name,
    required this.coverUrl,
    required this.followersText,
    required this.isFollowing,
    required this.isFollowLoading,
    required this.onToggleFollow,
    required this.onPlayPressed,
    required this.canManage,
    required this.onEdit,
    required this.onUploadSong,
    required this.onUploadAlbum,
  });

  final String name;
  final String coverUrl;
  final String followersText;
  final bool isFollowing;
  final bool isFollowLoading;
  final VoidCallback onToggleFollow;
  final VoidCallback onPlayPressed;

  final bool canManage;
  final VoidCallback onEdit;
  final VoidCallback onUploadSong;
  final VoidCallback onUploadAlbum;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final canPop = Navigator.of(context).canPop();

    return SizedBox(
      height: 360,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (coverUrl.isNotEmpty)
            Image.network(
              coverUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(color: Colors.grey[900]),
            )
          else
            Container(color: Colors.grey[900]),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  isDark
                      ? Colors.black.withOpacity(0.1)
                      : Colors.white.withOpacity(0.1),
                  isDark
                      ? Colors.black.withOpacity(0.9)
                      : Colors.white.withOpacity(0.9),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (canPop)
                        _CircleIconButton(
                          icon: Icons.arrow_back_ios_new_rounded,
                          onPressed: () => Navigator.of(context).pop(),
                        )
                      else
                        const SizedBox(width: 36, height: 36),
                      if (canManage)
                        Row(
                          children: [
                            _CircleIconButton(
                              icon: Icons
                                  .library_music_outlined, // ✅ upload album
                              onPressed: onUploadAlbum,
                            ),
                            const SizedBox(width: 10),
                            _CircleIconButton(
                              icon: Icons.cloud_upload_outlined, // upload song
                              onPressed: onUploadSong,
                            ),
                            const SizedBox(width: 10),
                            _CircleIconButton(
                              icon: Icons.edit_outlined,
                              onPressed: onEdit,
                            ),
                          ],
                        )
                      else
                        const SizedBox(width: 36, height: 36),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : Colors.black,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    followersText,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark
                          ? Colors.white.withOpacity(0.8)
                          : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _FollowButton(
                        isFollowing: isFollowing,
                        loading: isFollowLoading,
                        onPressed: onToggleFollow,
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: onPlayPressed,
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: const BoxDecoration(
                            color: AppColor.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            size: 32,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FollowButton extends StatelessWidget {
  const _FollowButton({
    super.key,
    this.onPressed,
    required this.isFollowing,
    required this.loading,
  });

  final VoidCallback? onPressed;
  final bool isFollowing;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final label = isFollowing ? 'Following' : 'Follow';

    final followedColor = isDark
        ? const Color.fromARGB(118, 255, 255, 255)
        : const Color.fromARGB(113, 0, 0, 0);

    final Color backgroundColor = isFollowing
        ? Colors.transparent
        : (isDark ? Colors.white : Colors.black);
    final Color foregroundColor =
        isFollowing ? followedColor : (isDark ? Colors.black : Colors.white);

    return ElevatedButton(
      onPressed: loading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: backgroundColor,
        foregroundColor: foregroundColor,
        elevation: isFollowing ? 0 : null,
        shadowColor: isFollowing ? Colors.transparent : null,
        shape: StadiumBorder(
          side: isFollowing
              ? BorderSide(color: followedColor, width: 1.2)
              : BorderSide.none,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      child: loading
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(
                  isFollowing
                      ? followedColor
                      : (isDark ? Colors.black : Colors.white),
                ),
              ),
            )
          : Text(label),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.onPressed,
  });

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onPressed,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.5),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: Colors.white),
      ),
    );
  }
}

class TopSongsSection extends StatefulWidget {
  const TopSongsSection({
    super.key,
    required this.songs,
    required this.canManageArtist,
    required this.onRequestDelete,
  });

  final List<SongEntity> songs;
  final bool canManageArtist;
  final Future<void> Function(SongEntity song) onRequestDelete;

  @override
  State<TopSongsSection> createState() => _TopSongsSectionState();
}

class _TopSongsSectionState extends State<TopSongsSection> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = context.isDarkMode;

    final songs = widget.songs;
    if (songs.isEmpty) return const SizedBox.shrink();

    final displaySongs =
        _showAll ? songs : (songs.length > 5 ? songs.sublist(0, 5) : songs);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Top songs',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const Spacer(),
              if (songs.length > 5)
                TextButton(
                  onPressed: () => setState(() => _showAll = !_showAll),
                  child: Text(_showAll ? 'Show less' : 'Show all'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ...List.generate(displaySongs.length, (index) {
            final song = displaySongs[index];
            return _TopSongRow(
              index: index + 1,
              song: song,
              canRequestDelete: widget.canManageArtist,
              onRequestDelete: () => widget.onRequestDelete(song),
              onTap: () {
                final player = context.read<SongPlayerCubit>();
                player.setQueueAndPlay(queue: songs, initialIndex: index);
              },
            );
          }),
        ],
      ),
    );
  }
}

class ArtistAlbumsSection extends StatelessWidget {
  const ArtistAlbumsSection({
    super.key,
    required this.albums,
    required this.showAll,
    required this.onToggleShowAll,
    required this.canManageArtist,
    required this.onRequestDeleteAlbum,
  });

  final List<AlbumEntity> albums;
  final bool showAll;
  final VoidCallback onToggleShowAll;

  final bool canManageArtist;
  final Future<void> Function(AlbumEntity album) onRequestDeleteAlbum;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = context.isDarkMode;

    final displayAlbums =
        showAll ? albums : (albums.length > 3 ? albums.sublist(0, 3) : albums);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Albums',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: onToggleShowAll,
                child: Text(showAll ? 'Show less' : 'Show all'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...displayAlbums.map(
            (album) => _ArtistAlbumRow(
              album: album,
              canRequestDelete: canManageArtist,
              onRequestDelete: () => onRequestDeleteAlbum(album),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AlbumDetailPage(album: album),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class ArtistBioSection extends StatelessWidget {
  const ArtistBioSection({
    super.key,
    required this.name,
    required this.coverUrl,
    required this.followersText,
    required this.bio,
    required this.showFullBio,
    required this.onToggleFullBio,
    required this.isFollowing,
    required this.isFollowLoading,
    required this.onToggleFollow,
  });

  final String name;
  final String coverUrl;
  final String followersText;
  final String bio;
  final bool showFullBio;
  final VoidCallback onToggleFullBio;
  final bool isFollowing;
  final bool isFollowLoading;
  final VoidCallback onToggleFollow;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final cardBg = isDark ? const Color(0xFF181818) : Colors.grey[100];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Introduction',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black,
                ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (coverUrl.isNotEmpty)
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.network(coverUrl, fit: BoxFit.cover),
                  )
                else
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Container(color: Colors.grey[700]),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white : Colors.black,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  followersText,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: isDark
                                        ? Colors.white.withOpacity(0.8)
                                        : Colors.black87,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _FollowButton(
                            isFollowing: isFollowing,
                            loading: isFollowLoading,
                            onPressed: onToggleFollow,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        bio,
                        maxLines: showFullBio ? null : 4,
                        overflow: showFullBio
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          color: isDark
                              ? Colors.white.withOpacity(0.9)
                              : Colors.black87,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: onToggleFullBio,
                          child: Text(
                            showFullBio ? 'Show less' : 'Show all',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ArtistAlbumRow extends StatelessWidget {
  const _ArtistAlbumRow({
    required this.album,
    required this.onTap,
    required this.canRequestDelete,
    this.onRequestDelete,
  });

  final AlbumEntity album;
  final VoidCallback onTap;

  final bool canRequestDelete;
  final VoidCallback? onRequestDelete;

  bool get _isNewRelease {
    final date = album.releaseDate;
    if (date == null) return false;
    final diff = DateTime.now().difference(date);
    return diff.inDays <= 30;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: 56,
                height: 56,
                child: (album.coverUrl != null && album.coverUrl!.isNotEmpty)
                    ? Image.network(album.coverUrl!, fit: BoxFit.cover)
                    : Container(color: Colors.grey[800]),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_isNewRelease)
                    Text(
                      'New release',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? Colors.white.withOpacity(0.9)
                            : Colors.black87,
                      ),
                    ),
                  if (_isNewRelease) const SizedBox(height: 2),
                  Text(
                    album.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Album • ${album.releaseDate?.year ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? Colors.white.withOpacity(0.7)
                          : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
            if (canRequestDelete)
              IconButton(
                tooltip: 'Request delete album',
                onPressed: onRequestDelete,
                icon: Icon(Icons.delete_outline,
                    color: isDark ? Colors.white : Colors.black87),
              ),
          ],
        ),
      ),
    );
  }
}

class _TopSongRow extends StatelessWidget {
  const _TopSongRow({
    required this.index,
    required this.song,
    required this.onTap,
    required this.canRequestDelete,
    this.onRequestDelete,
  });

  final int index;
  final SongEntity song;
  final VoidCallback onTap;

  final bool canRequestDelete;
  final VoidCallback? onRequestDelete;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: Text(
                '$index',
                style: TextStyle(
                  fontSize: 16,
                  color:
                      isDark ? Colors.white.withOpacity(0.7) : Colors.black87,
                ),
              ),
            ),
            const SizedBox(width: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: 48,
                height: 48,
                child: song.coverUrl != null && song.coverUrl!.isNotEmpty
                    ? Image.network(song.coverUrl!, fit: BoxFit.cover)
                    : Container(color: Colors.grey[800]),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Song · ${formatDecimalInt(song.streamCount ?? 0)} streams',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? Colors.white.withOpacity(0.7)
                          : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(Icons.more_vert_rounded,
                  color: isDark ? Colors.white : Colors.black87, size: 20),
              onPressed: () => showSongOptionsSheet(
                context,
                song: song,
                showBuy: true,
                showRequestDelete: canRequestDelete,
                onRequestDelete: onRequestDelete,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArtistPick {
  final String id;
  final String name;
  const _ArtistPick({required this.id, required this.name});
}

Future<List<_ArtistPick>?> _showArtistPickerDialog(
  BuildContext context, {
  required String title,
  required List<_ArtistPick> initialSelected,
  required String ownerArtistId,
}) async {
  final selected = <String, _ArtistPick>{
    for (final a in initialSelected) a.id: a,
  };

  Timer? debounce;
  String keyword = '';

  // Future<List<_ArtistPick>> searchOnce(String q) async {
  //   final col = FirebaseFirestore.instance.collection('artists');

  //   Query<Map<String, dynamic>> query = col.orderBy('name').limit(20);

  //   final text = q.trim();
  //   if (text.isNotEmpty) {
  //     // prefix search
  //     query =
  //         col.orderBy('name').startAt([text]).endAt(['$text\uf8ff']).limit(20);
  //   }

  //   final snap = await query.get();
  //   return snap.docs.map((d) {
  //     final data = d.data();
  //     return _ArtistPick(
  //       id: d.id,
  //       name: (data['name'] as String?)?.trim().isNotEmpty == true
  //           ? (data['name'] as String).trim()
  //           : d.id,
  //     );
  //   }).toList();
  // }
  // Future<List<_ArtistPick>> searchOnce(String q) async {
  //   final text = q.trim();
  //   if (text.length < 2) return []; // ✅ không fetch nếu quá ngắn

  //   // final key = text.toLowerCase(); // dùng nameLower nếu có

  //   final qs = await FirebaseFirestore.instance
  //       .collection('artists')
  //       // .orderBy('nameLower') // ✅ cần field nameLower
  //       // .startAt([key])
  //       // .endAt(['$key\uf8ff'])
  //       .limit(12)
  //       .get();

  //   return qs.docs.map((d) {
  //     final data = d.data();
  //     return _ArtistPick(
  //       id: d.id,
  //       name: ((data['name'] as String?) ?? d.id).trim(),
  //     );
  //   }).toList();
  // }
  // Future<List<_ArtistPick>> searchOnce(String q) async {
  //   final text = q.trim();
  //   if (text.length < 2) return [];

  //   final key = text.toLowerCase();

  //   try {
  //     final qs = await FirebaseFirestore.instance
  //         .collection('artists')
  //         // .orderBy('nameLower')
  //         // .startAt([text])
  //         // .endAt(['$key\uf8ff'])
  //         .limit(12)
  //         .get();

  //     return qs.docs.map((d) {
  //       final data = d.data();
  //       return _ArtistPick(
  //         id: d.id,
  //         name: ((data['name'] as String?) ?? d.id).trim(),
  //       );
  //     }).toList();
  //   } catch (e, st) {
  //     debugPrint('searchOnce error: $e\n$st');
  //     rethrow;
  //   }
  // }
  Future<List<_ArtistPick>> searchOnce(String q) async {
    final fs = FirebaseFirestore.instance;
    final col = fs.collection('artists');

    final text = q.trim();
    // ✅ empty -> show default list
    if (text.isEmpty) {
      final qs = await col.orderBy('name').limit(12).get();
      return qs.docs.map((d) {
        final data = d.data();
        return _ArtistPick(
          id: d.id,
          name: ((data['name'] as String?) ?? d.id).trim(),
        );
      }).toList();
    }

    // ✅ không search nếu quá ngắn (tuỳ bạn)
    if (text.length < 2) return [];

    // Firestore prefix search (case-sensitive)
    Future<List<_ArtistPick>> _queryPrefix(String s) async {
      final qs = await col
          .orderBy('name')
          .startAt([s])
          .endAt(['$s\uf8ff'])
          .limit(12)
          .get();

      return qs.docs.map((d) {
        final data = d.data();
        return _ArtistPick(
          id: d.id,
          name: ((data['name'] as String?) ?? d.id).trim(),
        );
      }).toList();
    }

    // 1) thử đúng như người dùng gõ
    var res = await _queryPrefix(text);
    if (res.isNotEmpty) return res;

    // 2) retry casing (để đỡ “lisa” không ra “LISA”)
    final upper = text.toUpperCase();
    if (upper != text) {
      res = await _queryPrefix(upper);
      if (res.isNotEmpty) return res;
    }

    final cap = text[0].toUpperCase() + text.substring(1).toLowerCase();
    if (cap != text && cap != upper) {
      res = await _queryPrefix(cap);
      if (res.isNotEmpty) return res;
    }

    final lower = text.toLowerCase();
    if (lower != text && lower != cap) {
      res = await _queryPrefix(lower);
      if (res.isNotEmpty) return res;
    }

    return [];
  }


//   return showDialog<List<_ArtistPick>?>(
//     context: context,
//     builder: (dctx) {
//       List<_ArtistPick> results = [];
//       bool loading = true;

//       void runSearch(StateSetter setState, String q) {
//         keyword = q;
//         debounce?.cancel();
//         debounce = Timer(const Duration(milliseconds: 250), () async {
//           try {
//             setState(() => loading = true);
//             final r = await searchOnce(keyword);
//             setState(() {
//               results = r;
//               loading = false;
//             });
//           } catch (_) {
//             setState(() => loading = false);
//           }
//         });
//       }

//       // initial load
//       WidgetsBinding.instance.addPostFrameCallback((_) {
//         // ignore: use_build_context_synchronously
//         if (Navigator.of(dctx).mounted) {
//           // run initial search (empty => list 20 artists)
//           (dctx as Element).markNeedsBuild();
//         }
//       });

//       return StatefulBuilder(
//         builder: (ctx, setState) {
//           // initial load once
//           if (loading && results.isEmpty && keyword.isEmpty) {
//             searchOnce('').then((r) {
//               if (!ctx.mounted) return;
//               setState(() {
//                 results = r;
//                 loading = false;
//               });
//             });
//           }

//           return AlertDialog(
//             title: Text(title),
//             content: SizedBox(
//               width: 520,
//               child: Column(
//                 mainAxisSize: MainAxisSize.min,
//                 children: [
//                   TextField(
//                     autofocus: true,
//                     decoration: const InputDecoration(
//                       prefixIcon: Icon(Icons.search),
//                       hintText: 'Search artist by name...',
//                     ),
//                     onChanged: (v) => runSearch(setState, v),
//                   ),
//                   const SizedBox(height: 12),
//                   if (selected.isNotEmpty)
//                     Align(
//                       alignment: Alignment.centerLeft,
//                       child: Wrap(
//                         spacing: 8,
//                         runSpacing: 8,
//                         children: selected.values.map((a) {
//                           final isOwner = a.id == ownerArtistId;
//                           return Chip(
//                             label: Text(isOwner ? '${a.name} (owner)' : a.name),
//                             onDeleted: isOwner
//                                 ? null
//                                 : () => setState(() => selected.remove(a.id)),
//                           );
//                         }).toList(),
//                       ),
//                     ),
//                   const SizedBox(height: 12),
//                   SizedBox(
//                     height: 320,
//                     child: loading
//                         ? const Center(child: CircularProgressIndicator())
//                         : ListView.separated(
//                             itemCount: results.length,
//                             separatorBuilder: (_, __) =>
//                                 const Divider(height: 1),
//                             itemBuilder: (_, i) {
//                               final a = results[i];
//                               final isSelected = selected.containsKey(a.id);
//                               return ListTile(
//                                 dense: true,
//                                 title: Text(a.name),
//                                 subtitle: Text(a.id),
//                                 trailing: isSelected
//                                     ? const Icon(Icons.check_circle)
//                                     : const Icon(Icons.circle_outlined),
//                                 onTap: () {
//                                   setState(() {
//                                     if (isSelected) {
//                                       // không cho bỏ owner
//                                       if (a.id == ownerArtistId) return;
//                                       selected.remove(a.id);
//                                     } else {
//                                       selected[a.id] = a;
//                                     }
//                                   });
//                                 },
//                               );
//                             },
//                           ),
//                   ),
//                 ],
//               ),
//             ),
//             actions: [
//               TextButton(
//                 onPressed: () => Navigator.pop(dctx, null),
//                 child: const Text('Cancel'),
//               ),
//               FilledButton(
//                 onPressed: () {
//                   debounce?.cancel();
//                   Navigator.pop(dctx, selected.values.toList());
//                 },
//                 child: const Text('Done'),
//               ),
//             ],
//           );
//         },
//       );
//     },
//   );
// }
  return showDialog<List<_ArtistPick>?>(
    context: context,
    builder: (dctx) {
      List<_ArtistPick> results = [];
      bool loading = false; // ✅ bắt đầu là false
      String keyword = '';

      Timer? debounce;

      void runSearch(StateSetter setState, String q) {
        keyword = q;

        debounce?.cancel();
        debounce = Timer(const Duration(milliseconds: 250), () async {
          final text = keyword.trim();

          // ✅ chưa đủ ký tự thì không fetch, không loading
          if (text.length < 2) {
            setState(() {
              results = [];
              loading = false;
            });
            return;
          }

          try {
            setState(() => loading = true);
            final r = await searchOnce(text);
            if (!(dctx as Element).mounted) return;
            setState(() {
              results = r;
              loading = false;
            });
          } catch (e) {
            debugPrint('runSearch error: $e');
            if (!(dctx as Element).mounted) return;
            setState(() => loading = false);
          }
        });
      }

      return StatefulBuilder(
        builder: (ctx, setState) {
          final text = keyword.trim();

          return AlertDialog(
            title: Text(title),
            content: SizedBox(
              width: 520,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    autofocus: true,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Type at least 2 characters...',
                    ),
                    onChanged: (v) => runSearch(setState, v),
                  ),
                  const SizedBox(height: 12),

                  // chips selected...
                  if (selected.isNotEmpty) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: selected.values.map((a) {
                          final isOwner = a.id == ownerArtistId;
                          return Chip(
                            label: Text(isOwner ? '${a.name} (owner)' : a.name),
                            onDeleted: isOwner
                                ? null
                                : () => setState(() => selected.remove(a.id)),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  SizedBox(
                    height: 320,
                    child: loading
                        ? const Center(child: CircularProgressIndicator())
                        : (text.length < 2)
                            ? const Center(
                                child: Text(
                                    'Type at least 2 characters to search'),
                              )
                            : (results.isEmpty)
                                ? const Center(child: Text('No results'))
                                : ListView.separated(
                                    itemCount: results.length,
                                    separatorBuilder: (_, __) =>
                                        const Divider(height: 1),
                                    itemBuilder: (_, i) {
                                      final a = results[i];
                                      final isSelected =
                                          selected.containsKey(a.id);
                                      return ListTile(
                                        dense: true,
                                        title: Text(a.name),
                                        subtitle: Text(a.id),
                                        trailing: isSelected
                                            ? const Icon(Icons.check_circle)
                                            : const Icon(Icons.circle_outlined),
                                        onTap: () {
                                          setState(() {
                                            if (isSelected) {
                                              if (a.id == ownerArtistId) return;
                                              selected.remove(a.id);
                                            } else {
                                              selected[a.id] = a;
                                            }
                                          });
                                        },
                                      );
                                    },
                                  ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  debounce?.cancel();
                  Navigator.pop(dctx, null);
                },
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  debounce?.cancel();
                  Navigator.pop(dctx, selected.values.toList());
                },
                child: const Text('Done'),
              ),
            ],
          );
        },
      );
    },
  );
}
