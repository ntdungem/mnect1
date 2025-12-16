import 'package:mnect/domain/entities/search/search.dart';
import 'package:mnect/domain/repository/search/search.dart';

class SearchAllUseCase {
  final SearchRepository repository;

  SearchAllUseCase(this.repository);

  Future<SearchResultEntity> call(String query) {
    return repository.searchAll(query);
  }
}
