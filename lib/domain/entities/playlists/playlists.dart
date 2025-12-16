class PlaylistEntity {
  final String id;
  final String title;
  final String? coverUrl;
  final String? ownerId;
  final bool isSystem;
  final String? status;
  final List<String>? songIds;

  PlaylistEntity({
    required this.id,
    required this.title,
    this.coverUrl,
    this.ownerId,
    required this.isSystem,
    this.status,
    this.songIds,
  });
}
