class AlbumEntity {
  final String id;
  final String title;
  final String? coverUrl;
  final List<String>? artistIds;
  final List<String>? artistNames;
  final DateTime? releaseDate;
  final String? status; 

  AlbumEntity({
    required this.id,
    required this.title,
    this.coverUrl,
    this.artistIds,
    this.artistNames,
    this.releaseDate,
    this.status,
  });

  String get mainArtistName {
    if (artistNames == null || artistNames!.isEmpty) return '';
    return artistNames!.first;
  }
}
