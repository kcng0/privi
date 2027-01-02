import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privi/application/gallery/gallery_controller.dart';
import 'package:privi/application/import/import_controller.dart';
import 'package:privi/data/services/gallery_service.dart';

class _Gallery extends GalleryService {
  @override
  Future<void> clearFileCache() async {}
}

void main() {
  test('a folder refresh ends when returning to the app restarts the listing',
      () async {
    var listings = 0;
    final container = ProviderContainer(
      overrides: [
        galleryServiceProvider.overrideWithValue(_Gallery()),
        galleryFoldersProvider.overrideWith((ref) async {
          listings++;
          await Future<void>.delayed(const Duration(milliseconds: 50));
          return const [];
        }),
      ],
    );
    addTearDown(container.dispose);
    // The home tab pauses its listeners while another route covers it.
    container.listen(galleryFoldersProvider, (_, __) {}).pause();
    final before = listings;

    final refresh = container
        .read(importControllerProvider.notifier)
        .refreshVisibleAfterReveal();
    while (listings == before) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    // What the app does on resume, for example after a system dialog.
    container.invalidate(galleryFoldersProvider);

    await refresh.timeout(const Duration(seconds: 3));
  });
}
