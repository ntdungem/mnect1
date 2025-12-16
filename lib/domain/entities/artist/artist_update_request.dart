class ArtistUpdateRequestEntity {
  final String id;
  final String artistId;
  final String userId;
  final String? newAvatarUrl;
  final String? newCoversUrl;
  final String? newBio;
  // final String? ownerUserId;

  /// pending | approved | rejected
  final String status;
  final String? rejectReason;

  ArtistUpdateRequestEntity({
    required this.id,
    required this.artistId,
    required this.userId,
    this.newCoversUrl,
    this.newAvatarUrl,
    this.newBio,
    required this.status,
    this.rejectReason,
    // this.ownerUserId,
  });

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';
}
