class ArtistEntity {
  final String id;
  final String name;
  final String? avatarUrl;
  final String? bio;
  final String? coversUrl; // ảnh cover cho trang nghệ sĩ (banner)
  final int? followers;
  final String? ownerUserId; // user tạo / sở hữu (nếu có)
  final String? status; // ví dụ: pending / approved / rejected

  ArtistEntity({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.bio,
    this.coversUrl,
    this.followers,
    this.ownerUserId,
    this.status,
  });

  /// Hiển thị follower dạng rút gọn, nếu cần dùng ở UI
  String get followersDisplay {
    if (followers == null) return '0';
    final value = followers!;
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }
    return value.toString();
  }
}
