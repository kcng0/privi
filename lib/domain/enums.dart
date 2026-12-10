// Domain enums. See docs/03-architecture/data-model.md and security.md.

/// Tags for the three always-present system albums.
enum SystemAlbumKind {
  all('all'),
  favorites('favorites'),
  recycle('recycle');

  const SystemAlbumKind(this.storageValue);
  final String storageValue;

  static SystemAlbumKind? fromStorage(String? value) {
    if (value == null) return null;
    for (final k in SystemAlbumKind.values) {
      if (k.storageValue == value) return k;
    }
    return null;
  }
}

/// App lock gate state.
enum LockStatus {
  /// Pattern (or legacy PIN) not yet configured — show setup flow.
  needsSetup,

  /// Vault is locked; require pattern (or biometric if enabled).
  locked,

  /// Vault is unlocked for this session.
  unlocked,
}

/// Filter for Visible and Invisible media browsing (all, photos only, or videos only).
enum MediaKindFilter {
  all('all'),
  image('image'),
  video('video');

  const MediaKindFilter(this.storageValue);

  final String storageValue;

  /// SQL/repository filter value (`null` = both photos and videos).
  bool? get isVideoFilter => switch (this) {
        MediaKindFilter.all => null,
        MediaKindFilter.image => false,
        MediaKindFilter.video => true,
      };

  bool matches({required bool isVideo}) => switch (this) {
        MediaKindFilter.all => true,
        MediaKindFilter.image => !isVideo,
        MediaKindFilter.video => isVideo,
      };

  MediaKindFilter get next => switch (this) {
        MediaKindFilter.all => MediaKindFilter.image,
        MediaKindFilter.image => MediaKindFilter.video,
        MediaKindFilter.video => MediaKindFilter.all,
      };

  static MediaKindFilter fromStorage(String? value) {
    return switch (value) {
      'image' => MediaKindFilter.image,
      'video' => MediaKindFilter.video,
      _ => MediaKindFilter.all,
    };
  }
}

/// Sort criteria for Invisible media grids (multi-select, ordered).
enum MediaSort {
  dateAddedDesc,
  dateAddedAsc,
  nameAsc,
  nameDesc,
  ratingDesc,
  ratingAsc,
}

/// Sort criteria for the Invisible home album shelf.
enum AlbumSort {
  createdAtDesc,
  createdAtAsc,
  nameAsc,
  nameDesc,
  ratingDesc,
  ratingAsc,
  custom,
}

enum AlbumViewMode { mosaic, list }

/// Rating filter for Invisible grids (`null` / all = no filter).
enum RatingFilter {
  all,
  unrated,
  hearts1,
  hearts2,
  hearts3,
  favorites,
}
