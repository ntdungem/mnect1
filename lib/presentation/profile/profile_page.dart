import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/core/configs/theme/app_color.dart';
import 'package:mnect/data/sources/playlists/playlists_firebase_service.dart';
import 'package:mnect/presentation/artist/page/artist_page.dart';
import 'package:mnect/presentation/home/widget/my_playlists.dart';
import 'package:mnect/service_locator.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:mnect/domain/entities/playlists/playlists.dart';
import 'package:mnect/presentation/home/widget/my_playlists.dart'
    show SmartPlaylistCover;
import 'package:mnect/presentation/home/widget/playlist_detail.dart'; // TODO: dùng khi điều hướng

class UserProfilePage extends StatefulWidget {
  /// Nếu không truyền userId thì sẽ mặc định dùng current user.
  const UserProfilePage({super.key, this.userId});

  final String? userId;

  @override
  State<UserProfilePage> createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> {
  late final String _targetUserId;
  late final bool _isCurrentUser;
  final PlaylistsFirebaseService _playlistService =
      sl<PlaylistsFirebaseService>();


  @override
  void initState() {
    super.initState();
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    _targetUserId = widget.userId ?? currentUid ?? '';
    _isCurrentUser = widget.userId == null || widget.userId == currentUid;
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> _userStream() {
    return FirebaseFirestore.instance
        .collection('users')
        .doc(_targetUserId)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _playlistsStream() {
    // chỉ lấy các playlist mà user là owner, bỏ qua isSystem = true
    return FirebaseFirestore.instance
        .collection('playlists')
        .where('ownerId', isEqualTo: _targetUserId)
        // .where('isSystem', isEqualTo: false)
        // .where('isPublic', isEqualTo: false)
        .snapshots();
  }

  Future<PaletteGenerator> _generatePalette(String? imageUrl) async {
    ImageProvider provider;

    if (imageUrl != null && imageUrl.isNotEmpty) {
      provider = NetworkImage(imageUrl);
    } else {
      // fallback – có thể thay bằng asset avatar mặc định của bạn
      provider = const AssetImage('D:/LVTN/mnect/asset/simages/default_avatar.png');
    }

    return PaletteGenerator.fromImageProvider(provider);
  }

  Future<void> _showEditProfileSheet(
    BuildContext context,
    Map<String, dynamic> userData,
  ) async {
    final nameController = TextEditingController(
      text: (userData['fullname'] ?? userData['displayName'] ?? '') as String?,
    );
        final theme = Theme.of(context);
    final isDark = context.isDarkMode;

    String? currentAvatarUrl = userData['avatarUrl'] as String?;
    File? pickedImageFile;
    bool isSaving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark? Color(0xFF121212):Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> pickImage() async {
              final picker = ImagePicker();
              final picked = await picker.pickImage(
                source: ImageSource.gallery,
                imageQuality: 85,
              );
              if (picked != null) {
                setModalState(() {
                  pickedImageFile = File(picked.path);
                });
              }
            }

            Future<void> save() async {
              if (isSaving) return;
              setModalState(() => isSaving = true);

              try {
                String? newAvatarUrl = currentAvatarUrl;

                // Nếu có chọn ảnh mới -> upload lên Storage
                if (pickedImageFile != null) {
                  final storageRef = FirebaseStorage.instance
                      .ref()
                      .child('avatars')
                      .child('users')
                      .child('$_targetUserId.jpg');

                  await storageRef.putFile(pickedImageFile!);
                  newAvatarUrl = await storageRef.getDownloadURL();
                }
                final String newName = nameController.text.trim();

                final updateData = <String, dynamic>{
                  'fullname': newName,
                  'updatedAt': FieldValue.serverTimestamp(),
                };
                if (newAvatarUrl != null) {
                  updateData['avatarUrl'] = newAvatarUrl;
                }

                // Dùng batch để đồng bộ cả users và artists
                final batch = FirebaseFirestore.instance.batch();
            final userRef =
                    FirebaseFirestore.instance
                    .collection('users').doc(_targetUserId);
                batch.update(userRef, updateData);

                // Tìm các artist thuộc user này (nếu có)
                final artistQuery = await FirebaseFirestore.instance
                    .collection('artists')
                    .where('ownerUserId', isEqualTo: _targetUserId)
                    .get();

                for (final doc in artistQuery.docs) {
                  final artistUpdate = <String, dynamic>{
                    'name': newName,
                  };
                  if (newAvatarUrl != null) {
                    artistUpdate['avatarUrl'] = newAvatarUrl;
                  }
                  batch.update(doc.reference, artistUpdate);
                }

                await batch.commit();

                if (mounted) {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    const SnackBar(content: Text('Saved')),
                  );
                }
              } catch (e) {
                setModalState(() => isSaving = false);
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(content: Text('Lỗi khi lưu: $e')),
                );
              }
            }

            final bottomPadding = MediaQuery.of(context).viewInsets.bottom + 16;

            return Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const Text(
                    'Edit profile',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: pickImage,
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: pickedImageFile != null
                              ? Image.file(
                                  pickedImageFile!,
                                  width: 80,
                                  height: 80,
                                  fit: BoxFit.cover,
                                )
                              : (currentAvatarUrl != null &&
                                      currentAvatarUrl.isNotEmpty)
                                  ? Image.network(
                                      currentAvatarUrl,
                                      width: 80,
                                      height: 80,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          _avatarFallback(size: 80),
                                    )
                                  : _avatarFallback(size: 80),
                        ),
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: Colors.black26,
                            ),
                            child: const Icon(
                              Icons.camera_alt_outlined,
                              size: 24,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Display name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: isSaving ? null : save,
                      child: isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Save'),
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

  Future<void> _showCreatePlaylistSheet(BuildContext context) async {
    final isDark = context.isDarkMode;
    final titleCtrl = TextEditingController();
    bool isSaving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF121212) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            Future<void> save() async {
              final title = titleCtrl.text.trim();
              if (title.isEmpty) {
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(content: Text('Please enter playlist name')),
                );
                return;
              }
              if (isSaving) return;

              setSheetState(() => isSaving = true);

              final either = await _playlistService.createUserPlaylist(title);

              either.fold(
                (err) {
                  setSheetState(() => isSaving = false);
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(content: Text(err.toString())),
                  );
                },
                (result) {
                  // createUserPlaylist đang return Right(PlaylistEntity)
                  final created = result as PlaylistEntity;

                  Navigator.of(sheetContext).pop();

                  // Optional: mở thẳng playlist vừa tạo
                  Navigator.of(this.context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          PlaylistDetailPage(playlistId: created.id),
                    ),
                  );
                },
              );
            }

            final bottomPad =
                MediaQuery.of(sheetContext).viewInsets.bottom + 16;

            return Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPad),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const Text(
                    'Create playlist',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleCtrl,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => save(),
                    decoration: const InputDecoration(
                      labelText: 'Playlist name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: isSaving ? null : save,
                      child: isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Create'),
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


  Widget _avatarFallback({double size = 64}) {
    return Container(
      width: size,
      height: size,
      color: Colors.grey.shade800,
      child: const Icon(Icons.person, color: Colors.white),
    );
  }

  Widget _playlistCoverFallback() {
    return Container(
      width: 56,
      height: 56,
      color: Colors.grey.shade800,
      child: const Icon(
        Icons.music_note,
        color: Colors.white,
      ),
    );
  }


  Future<void> _showFollowingArtistsDialog(
    BuildContext context,
    List<String> artistIds,
  ) async {
    if (artistIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You are not following any artist yet')),
      );
      return;
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          backgroundColor: isDark ? const Color(0xFF121212) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxHeight: 420,
              minWidth: 280,
              maxWidth: 400,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Following artists',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(dialogContext).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Body: danh sách nghệ sĩ
                  Expanded(
                    child: FutureBuilder<
                        List<DocumentSnapshot<Map<String, dynamic>>>>(
                      future: Future.wait(
                        artistIds.map(
                          (id) => FirebaseFirestore.instance
                              .collection('artists')
                              .doc(id)
                              .get(),
                        ),
                      ),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        if (snapshot.hasError) {
                          return Center(
                            child: Text(
                              'Error when loading artists: ${snapshot.error}',
                              style: const TextStyle(color: Colors.red),
                            ),
                          );
                        }

                        final docs = (snapshot.data ?? [])
                            .where((d) => d.exists)
                            .toList();

                        if (docs.isEmpty) {
                          return const Center(
                            child: Text('No artist found'),
                          );
                        }

                        return ListView.separated(
                          itemCount: docs.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 1, thickness: 0.4),
                          itemBuilder: (context, index) {
                            final data = docs[index].data()!;
                            final artistId = docs[index].id;
                            final artistName = (data['name'] ??
                                data['displayName'] ??
                                'Unknown artist') as String;
                            final imageUrl = (data['avatarUrl'] ??
                                data['imageUrl'] ??
                                '') as String;

                            return _FollowedArtistItem(
                              name: artistName,
                              imageUrl: imageUrl,
                              onTap: () {
                                // đóng dialog trước
                                Navigator.of(dialogContext).pop();

                                // TODO: điều hướng sang trang nghệ sĩ
                                // Thay ArtistProfilePage bằng trang nghệ sĩ thật của bạn
                                // import file tương ứng ở trên.
                                Navigator.of(this.context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ArtistProfilePage(
                                      artistId: artistId,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }



  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = context.isDarkMode;

    return Scaffold(
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _userStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError ||
              !snapshot.hasData ||
              !snapshot.data!.exists) {
            return const Center(
              child: Text("Can't find user"),
            );
          }

          final userData = snapshot.data!.data()!;
          final avatarUrl = userData['avatarUrl'] as String?;
          final fullName = (userData['fullname'] ??
              userData['displayName'] ??
              '') as String?;
          final displayName = (fullName!.isNotEmpty) ? fullName : 'Mnect user';
          final followedArtistIds =
              (userData['followedArtistIds'] as List<dynamic>? ?? [])
                  .cast<String>();
          final int followedArtistCount = followedArtistIds.length;
          return SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header với gradient động
                        FutureBuilder<PaletteGenerator>(
                          future: _generatePalette(avatarUrl),
                          builder: (context, paletteSnap) {
                            final dominantColor =
                                paletteSnap.data?.dominantColor?.color ??
                                    const Color(0xFF2E3A23);

                            final gradientColors = [
                              dominantColor.withOpacity(0.9),
                             isDark? Colors.black:Colors.white,
                            ];

                            return Container(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 40, 16, 24),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: gradientColors,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        child: avatarUrl != null &&
                                                avatarUrl.isNotEmpty
                                            ? Image.network(
                                                avatarUrl,
                                                width: 80,
                                                height: 80,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) =>
                                                    _avatarFallback(size: 80),
                                              )
                                            : _avatarFallback(size: 80),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              displayName!,
                                              style: const TextStyle(
                                                fontSize: 26,
                                                fontWeight: FontWeight.bold,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            
                                            GestureDetector(
                                              onTap: () =>
                                                  _showFollowingArtistsDialog(
                                                      context,
                                                      followedArtistIds),
                                              child: Text(
                                                'Following: $followedArtistCount',
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w400,
                                                  decoration: TextDecoration
                                                      .underline, // optional: cho cảm giác “nhấn được”
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),

                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  if (_isCurrentUser)
                                    SizedBox(
                                      height: 36,
                                      child: FilledButton(
                                        style: FilledButton.styleFrom(
                                          backgroundColor:isDark? Colors.white:Colors.black,
                                          foregroundColor:isDark? Colors.black:Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 20,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                        ),
                                        onPressed: () => _showEditProfileSheet(
                                            context, userData),
                                        child: const Text(
                                          'Edit',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),

                        const SizedBox(height: 16),

                        // Danh sách playlist
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Playlist',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (_isCurrentUser)
                                IconButton(
                                  icon: const Icon(Icons.add),
                                  tooltip: 'Create playlist',
                                  onPressed: () =>
                                      _showCreatePlaylistSheet(context),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),

                        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                          stream: _playlistsStream(),
                          builder: (context, playlistSnap) {
                            if (playlistSnap.connectionState ==
                                    ConnectionState.waiting &&
                                !playlistSnap.hasData) {
                              return const Padding(
                                padding: EdgeInsets.only(top: 24),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              );
                            }

                            if (playlistSnap.hasError) {
                              return Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(
                                  'Lỗi khi tải danh sách phát: ${playlistSnap.error}',
                                  style: const TextStyle(color: Colors.red),
                                ),
                              );
                            }

                            final docs = playlistSnap.data?.docs ?? [];
                            if (docs.isEmpty) {
                              return Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 16),
                                child: Text(
                                  'You have never created any playlist',
                                  style: TextStyle(color:isDark? Colors.white70:Colors.black),
                                ),
                              );
                            }

                            return ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              padding: const EdgeInsets.only(
                                  left: 16, right: 16, bottom: 24),
                              itemCount: docs.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final p = docs[index].data();
                                final title =
                                    p['title'] as String? ?? 'Playlist';
                                final coverUrl = p['coverUrl'] as String? ?? '';

                                return GestureDetector(
                                  onTap: () {
                                    // TODO: điều hướng sang PlaylistDetailPage
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => PlaylistDetailPage(
                                          playlistId: docs[index].id,
                                        ),
                                      ),
                                    );
                                    
                                  },
                                  child: Row(
                                    children: [
                                      // 🔁 Dùng SmartPlaylistCover thay cho logic cũ
                                      Builder(
                                        builder: (_) {
                                          final raw = docs[index].data();
                                          final title =
                                              raw['title'] as String? ??
                                                  'Playlist';
                                          final coverUrl =
                                              raw['coverUrl'] as String? ?? '';
                                          final ownerId =
                                              raw['ownerId'] as String?;
                                          final isSystem =
                                              raw['isSystem'] as bool? ?? false;
                                          final songIds = (raw['songIds']
                                                      as List<dynamic>? ??
                                                  [])
                                              .map((e) => e.toString())
                                              .toList();

                                          final playlistEntity = PlaylistEntity(
                                            id: docs[index].id,
                                            title: title,
                                            coverUrl: coverUrl,
                                            ownerId: ownerId,
                                            isSystem: isSystem,
                                            songIds: songIds,
                                          );

                                          return SmartPlaylistCover(
                                            playlist: playlistEntity,
                                            size: 56,
                                            // borderRadius: 8,
                                          );
                                        },
                                      ),

                                      const SizedBox(width: 12),

                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              title,
                                              style: TextStyle(
                                                color: isDark
                                                    ? Colors.white
                                                    : Colors.black,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  // child: Row(
                                  //   children: [
                                  //     ClipRRect(
                                  //       borderRadius: BorderRadius.circular(8),
                                  //       child:
                                  //         coverUrl.isNotEmpty
                                  //           ? Image.network(
                                  //               coverUrl,
                                  //               width: 56,
                                  //               height: 56,
                                  //               fit: BoxFit.cover,
                                  //               errorBuilder: (_, __, ___) =>
                                  //                   _playlistCoverFallback(),
                                  //             )
                                  //           : _playlistCoverFallback(),
                                  //     ),
                                  //     const SizedBox(width: 12),
                                  //     Expanded(
                                  //       child: Column(
                                  //         crossAxisAlignment:
                                  //             CrossAxisAlignment.start,
                                  //         children: [
                                  //           Text(
                                  //             title,
                                  //             style: TextStyle(
                                  //               color: isDark? Colors.white:Colors.black,
                                  //               fontSize: 16,
                                  //               fontWeight: FontWeight.w600,
                                  //             ),
                                  //             maxLines: 1,
                                  //             overflow: TextOverflow.ellipsis,
                                  //           ),
                                  //         ],
                                  //       ),
                                  //     ),
                                  //   ],
                                  // ),
                                );
                              },
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
class _FollowedArtistItem extends StatelessWidget {
  const _FollowedArtistItem({
    super.key,
    required this.name,
    required this.imageUrl,
    required this.onTap,
  });

  final String name;
  final String? imageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : Colors.black;
    final Color secondaryTextColor = isDark ? Colors.white70 : Colors.black54;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Row(
          children: [
            _buildArtistAvatar(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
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
                    'Artist',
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
            // const SizedBox(width: 8),
            // Icon(
            //   Icons.more_vert_rounded,
            //   size: 20,
            //   color: secondaryTextColor,
            // ),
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

    if (imageUrl == null || imageUrl!.isEmpty) {
      return ClipOval(child: placeholder);
    }

    return ClipOval(
      child: Image.network(
        imageUrl!,
        width: 48,
        height: 48,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder,
      ),
    );
  }
}
