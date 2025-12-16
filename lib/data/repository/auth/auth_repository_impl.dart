import 'package:dartz/dartz.dart';
import 'package:mnect/data/models/auth/create_user_req.dart';
import 'package:mnect/data/models/auth/signin_user_req.dart';
import 'package:mnect/data/sources/auth/auth_firebase_service.dart';
import 'package:mnect/domain/repository/auth/auth.dart';
import 'package:mnect/service_locator.dart';

class AuthRepositoryImpl extends AuthRepository {
  @override
  Future<Either> signin(SigninUserReq signinUserReq) async {
    return await sl<AuthFirebaseService>().signin(signinUserReq);
  }

  @override
  Future<Either> signup(CreateUserReq createUserReq) async {
    return await sl<AuthFirebaseService>().signup(createUserReq);
  }
  
}