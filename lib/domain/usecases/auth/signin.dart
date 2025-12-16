import 'package:dartz/dartz.dart';
import 'package:mnect/core/usecase/usecase.dart';
import 'package:mnect/data/models/auth/create_user_req.dart';
import 'package:mnect/data/models/auth/signin_user_req.dart';
import 'package:mnect/domain/repository/auth/auth.dart';
import 'package:mnect/service_locator.dart';

class SigninUsecase implements UseCase<Either, SigninUserReq> {
  @override
  Future<Either> call({SigninUserReq? params}) {
    return sl<AuthRepository>().signin(params!);
  }
}
