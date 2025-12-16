class SongEntity {
  final String id;
  final String title;

  /// list ID nghệ sĩ = dữ liệu raw lấy từ field `artists` trong songs
  final List<String>? artistIds;

  /// tên nghệ sĩ sau khi JOIN từ collection `artists`
  final List<String>? artistNames;

  final String? albumId;
  final String? type;
  final String? audioUrl;
  final String? imageUrl;
  final int? duration;
  final DateTime? releaseDate;
  final String? albumCoverUrl; // cover từ album (nếu cần)
  final int? price;
  final String? status;
  /// cấu hình đoạn teaser (preview) cho user chưa mua
  final int? teaserStart; // default 0s
  final int? teaserDuration; // default 30s
  final int? streamCount;


  SongEntity({
    required this.id,
    required this.title,
    this.artistIds,
    this.artistNames,
    this.albumId,
    this.type,
    this.audioUrl,
    this.imageUrl,
    this.duration,
    this.releaseDate,
    this.albumCoverUrl,
    this.price,
    this.status,
    this.teaserStart = 0,
    this.teaserDuration = 30,
    this.streamCount = 0,
  });

  String get mainArtistName {
    if (artistNames == null || artistNames!.isEmpty) return '';
    return artistNames!.first;
  }

  String get artistsDisplay => artistNames!.join(', ');

  String? get coverUrl =>
      (imageUrl != null && imageUrl!.isNotEmpty) ? imageUrl : albumCoverUrl;
}
