import 'package:cloud_firestore/cloud_firestore.dart';

class DashboardCounts {
  final int totalArtists;
  final int pendingArtists;
  final int pendingArtistRequests;
  final int pendingUserRequests;

  final int totalAlbums;
  final int pendingAlbums;

  final int totalSongs;
  final int pendingSongs;

  final int totalUsers;
  final int totalPlaylists;

  DashboardCounts({
    required this.totalArtists,
    required this.pendingArtists,
    required this.pendingArtistRequests,
    required this.pendingUserRequests,
    required this.totalAlbums,
    required this.pendingAlbums,
    required this.totalSongs,
    required this.pendingSongs,
    required this.totalUsers,
    required this.totalPlaylists,
  });
}

class DashboardService {
  final FirebaseFirestore _firestore;

  DashboardService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<DashboardCounts> loadCounts() async {
    final futures = await Future.wait([
      // Artists
      _firestore.collection('artists').get(),
      _firestore
          .collection('artists')
          .where('status', isEqualTo: 'pending')
          .get(),

      // Artist update requests (pending)
      _firestore
          .collection('artistUpdateRequests')
          .where('status', isEqualTo: 'pending')
          .get(),

      _firestore
          .collection('userUpdateRequests')
          .where('status', isEqualTo: 'pending')
          .get(),

      // Albums
      _firestore.collection('albums').get(),
      _firestore
          .collection('albums')
          .where('status', isEqualTo: 'pending')
          .get(),

      // Songs
      _firestore.collection('songs').get(),
      _firestore
          .collection('songs')
          .where('status', isEqualTo: 'pending')
          .get(),

      // Users
      _firestore.collection('users').get(),

      // Playlists
      _firestore.collection('playlists').get(),
    ]);

    final artistsSnap = futures[0] as QuerySnapshot;
    final pendingArtistsSnap = futures[1] as QuerySnapshot;
    final pendingArtistReqSnap = futures[2] as QuerySnapshot;
    final pendingUserReqSnap = futures[3] as QuerySnapshot;
    final albumsSnap = futures[4] as QuerySnapshot;
    final pendingAlbumsSnap = futures[5] as QuerySnapshot;
    final songsSnap = futures[6] as QuerySnapshot;
    final pendingSongsSnap = futures[7] as QuerySnapshot;
    final usersSnap = futures[8] as QuerySnapshot;
    final playlistsSnap = futures[9] as QuerySnapshot;

    return DashboardCounts(
      totalArtists: artistsSnap.size,
      pendingArtists: pendingArtistsSnap.size,
      pendingArtistRequests: pendingArtistReqSnap.size,
      pendingUserRequests: pendingUserReqSnap.size,
      totalAlbums: albumsSnap.size,
      pendingAlbums: pendingAlbumsSnap.size,
      totalSongs: songsSnap.size,
      pendingSongs: pendingSongsSnap.size,
      totalUsers: usersSnap.size,
      totalPlaylists: playlistsSnap.size,
    );
  }
}
