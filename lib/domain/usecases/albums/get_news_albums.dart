import 'package:dartz/dartz.dart';
import 'package:mnect/core/usecase/usecase.dart';
import 'package:mnect/domain/repository/albums/albums.dart';
import 'package:mnect/service_locator.dart';

class GetNewsAlbumsUsecase implements UseCase<Either, dynamic> {
  @override
  Future<Either> call({params}) async {
    return await sl<AlbumsRepository>().getNewsAlbums();
  }
}
