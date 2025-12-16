import 'package:dartz/dartz.dart';
import 'package:mnect/core/usecase/usecase.dart';
import 'package:mnect/data/models/auth/create_user_req.dart';

import 'package:mnect/domain/repository/auth/auth.dart';
import 'package:mnect/domain/repository/songs/songs.dart';
import 'package:mnect/service_locator.dart';

class GetNewSongsUsecase implements UseCase<Either, dynamic> {
  @override
  Future<Either> call({params}) async {
    return await sl<SongsRepository>().getNewSongs();
  }
}
