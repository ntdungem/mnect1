import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mnect_admin/data/models/user_model.dart';

class UserService {
  final FirebaseFirestore _firestore;

  UserService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _usersCol =>
      _firestore.collection('users');

  Stream<List<AppUserModel>> streamUsers() {
    return _usersCol.orderBy('createAt', descending: true).snapshots().map(
          (snap) =>
              snap.docs.map((d) => AppUserModel.fromFirestore(d)).toList(),
        );
  }

  Future<void> updateRole({
    required String userId,
    required String role,
  }) async {
    await _usersCol.doc(userId).update({
      'role': role,
      // 'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateRoleAndArtistLink({
    required String userId,
    required String role,
    String? artistId,
  }) async {
    await _usersCol.doc(userId).update({
      'role': role,
      'artistId': artistId,
      // nếu muốn: 'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Future<void> updateBanStatus({
  //   required String userId,
  //   required bool isBanned,
  // }) async {
  //   await _usersCol.doc(userId).update({
  //     'isBanned': isBanned,
  //     'updatedAt': FieldValue.serverTimestamp(),
  //   });
  // }

  Future<void> updateBalance({
    required String userId,
    required int newBalance,
  }) async {
    await _usersCol.doc(userId).update({
      'balance': newBalance,
      // 'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
