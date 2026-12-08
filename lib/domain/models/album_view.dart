import 'album.dart';
import 'media_item.dart';

/// Album row for the Home screen: album + live count + optional cover.
class AlbumView {
  const AlbumView({
    required this.album,
    required this.count,
    int? totalCount,
    this.cover,
  }) : totalCount = totalCount ?? count;

  final Album album;
  final int count;

  /// Unfiltered active media count across photos and videos, used to tell
  /// genuinely empty user albums (`totalCount == 0`) apart from albums hidden
  /// by an active photo-only or video-only filter (`count == 0 && totalCount > 0`).
  final int totalCount;
  final MediaItem? cover;
}
