import 'package:equatable/equatable.dart';
import 'package:mnect/presentation/search/page/search_page.dart';

class SearchState extends Equatable {
  final String query;
  final bool isLoading;
  final List<SearchItemViewModel> results;
  final String? errorMessage;

  const SearchState({
    required this.query,
    required this.isLoading,
    required this.results,
    this.errorMessage,
  });

  factory SearchState.initial() => const SearchState(
        query: '',
        isLoading: false,
        results: [],
        errorMessage: null,
      );

  SearchState copyWith({
    String? query,
    bool? isLoading,
    List<SearchItemViewModel>? results,
    String? errorMessage,
  }) {
    return SearchState(
      query: query ?? this.query,
      isLoading: isLoading ?? this.isLoading,
      results: results ?? this.results,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [query, isLoading, results, errorMessage];
}
