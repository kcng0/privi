import 'package:flutter_test/flutter_test.dart';
import 'package:privi/domain/models/media_item.dart';
import 'package:privi/domain/models/playlist.dart';

MediaItem _video(String id) => MediaItem(
      id: id,
      privatePath: '/tmp/$id.mp4',
      originalName: '$id.mp4',
      mimeType: 'video/mp4',
      isVideo: true,
      rating: 0,
      dateAdded: DateTime(2026),
      sizeBytes: 1,
    );

List<String> _remaining(Playlist playlist) {
  final ids = [playlist.current!.id];
  while (playlist.hasNext) {
    playlist.next();
    ids.add(playlist.current!.id);
  }
  return ids;
}

void main() {
  for (final shuffle in [false, true]) {
    test('clips take the current place in the order, shuffle: $shuffle', () {
      final playlist = Playlist(
        items: [for (final id in 'abcde'.split('')) _video(id)],
        shuffle: shuffle,
      )
        ..next()
        ..next();
      final before = Playlist(items: playlist.items);
      final after = <String>[];
      final probe = playlist.replacingCurrent([playlist.current!]);
      while (probe.hasNext) {
        probe.next();
        after.add(probe.current!.id);
      }
      final removed = playlist.current!.id;

      final replaced =
          playlist.replacingCurrent([_video('clip-1'), _video('clip-2')]);

      expect(replaced.shuffle, shuffle);
      expect(replaced.length, before.length + 1);
      expect(replaced.items.map((item) => item.id), isNot(contains(removed)));
      expect(_remaining(replaced), ['clip-1', 'clip-2', ...after]);
    });
  }
}
