import 'package:dartz/dartz.dart';
import 'package:mnect/core/usecase/usecase.dart';
import 'package:mnect/data/models/auth/create_user_req.dart';
import 'package:mnect/domain/repository/auth/auth.dart';
import 'package:mnect/service_locator.dart';

class SignupUsecase implements UseCase<Either, CreateUserReq> {
  @override
  Future<Either> call({CreateUserReq? params}) {
    return sl<AuthRepository>().signup(params!);
  }
}
