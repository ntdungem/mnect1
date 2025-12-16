
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:mnect/data/models/auth/create_user_req.dart';
import 'package:mnect/data/models/auth/signin_user_req.dart';

abstract class AuthFirebaseService {
  Future<Either> signup(CreateUserReq createUserReq);

  Future<Either> signin(SigninUserReq signinUserReq);
}

class AuthFirebaseServiceImpl extends AuthFirebaseService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Future<Either> signup(CreateUserReq createUserReq) async {
    try {
      // 1. Tạo account trong Firebase Auth
      final UserCredential userCredential =
          await _auth.createUserWithEmailAndPassword(
        email: createUserReq.email.trim(),
        password: createUserReq.password,
      );

      final User? user = userCredential.user;
      if (user == null) {
        return const Left('Không tạo được tài khoản, vui lòng thử lại!');
      }

      // 2. Tạo document trong collection `users`
      final timestamp = FieldValue.serverTimestamp();

      await _firestore.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'fullname': createUserReq.fullName.trim(),
        'email': createUserReq.email.trim(),

        // Các field mới theo model hiện tại
        'avatarUrl': null, // sau này user tự đổi avatar
        'role': 'user', // mặc định là user thường
        'balance': 0, // số dư ban đầu = 0
        'artistId': null, // chưa link artist
        'followedArtistIds': <String>[], // chưa follow ai

        'createAt': timestamp,
        'updatedAt': timestamp,
      });

      return const Right('Sign up was successful');
    } on FirebaseAuthException catch (e) {
      String message;

      switch (e.code) {
        case 'weak-password':
          message = 'The password provided is too weak!';
          break;
        case 'email-already-in-use':
          message = 'An account already exists with that email!';
          break;
        case 'invalid-email':
          message = 'Email không hợp lệ!';
          break;
        default:
          message = 'Đăng ký thất bại, vui lòng thử lại!';
      }

      return Left(message);
    } catch (e) {
      // Lỗi ngoài FirebaseAuth (vd: Firestore)
      return Left('Đăng ký thất bại: $e');
    }
  }

  @override
  Future<Either> signin(SigninUserReq signinUserReq) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: signinUserReq.email.trim(),
        password: signinUserReq.password,
      );

      return const Right('Sign in was successful');
    } on FirebaseAuthException catch (e) {
      String message;

      switch (e.code) {
        case 'invalid-email':
        case 'user-not-found':
          message = 'Not user found that email!';
          break;
        case 'wrong-password':
        case 'invalid-credential':
          message = 'Wrong password provided for that user!';
          break;
        default:
          message = 'Đăng nhập thất bại, vui lòng thử lại!';
      }

      return Left(message);
    } catch (e) {
      return Left('Đăng nhập thất bại: $e');
    }
  }
}
