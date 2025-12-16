import 'package:mnect/domain/entities/search/search.dart';

abstract class SearchRepository {
  Future<SearchResultEntity> searchAll(String query);
}
