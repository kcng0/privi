import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privi/application/gallery/gallery_controller.dart';
import 'package:privi/application/providers.dart';
import 'package:privi/application/settings/settings_controller.dart';
import 'package:privi/data/db/database.dart';
import 'package:privi/data/repositories/album_repository.dart';
import 'package:privi/data/repositories/media_repository.dart';
import 'package:privi/data/services/vault_storage_service.dart';
import 'package:privi/domain/enums.dart';
import 'package:privi/domain/models/album.dart';
import 'package:privi/domain/models/album_view.dart';
import 'package:privi/domain/models/media_item.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/open.dart';

ProviderContainer _createContainer(
  SharedPreferences preferences, {
  AppDatabase? database,
}) {
  return ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      if (database != null) databaseProvider.overrideWithValue(database),
    ],
  );
}

Future<List<AlbumView>> _readAlbums(ProviderContainer container) async {
  final completer = Completer<List<AlbumView>>();
  final sub = container.listen<AsyncValue<List<AlbumView>>>(
    albumsProvider,
    (_, next) {
      if (completer.isCompleted) return;
      if (next.hasError) {
        completer.completeError(next.error!, next.stackTrace);
      } else if (next.hasValue && !next.isLoading) {
        completer.complete(next.requireValue);
      }
    },
    fireImmediately: true,
  );
  try {
    return await completer.future;
  } finally {
    sub.close();
  }
}

MediaItem _item({
  required String id,
  required bool isVideo,
  required DateTime dateAdded,
  int rating = 0,
}) {
  return MediaItem(
    id: id,
    privatePath: isVideo ? '/vault/$id.mp4' : '/vault/$id.jpg',
    originalName: isVideo ? '$id.mp4' : '$id.jpg',
    mimeType: isVideo ? 'video/mp4' : 'image/jpeg',
    isVideo: isVideo,
    rating: rating,
    dateAdded: dateAdded,
    sizeBytes: 1,
  );
}

void main() {
  if (Platform.isLinux) {
    open.overrideFor(OperatingSystem.linux, () {
      try {
        return DynamicLibrary.open('libsqlite3.so');
      } catch (_) {
        return DynamicLibrary.open('libsqlite3.so.0');
      }
    });
  }

  test('defaults to MediaKindFilter.all when unset or unknown', () async {
    SharedPreferences.setMockInitialValues({});
    final emptyPrefs = await SharedPreferences.getInstance();
    final defaultContainer = _createContainer(emptyPrefs);
    addTearDown(defaultContainer.dispose);

    expect(
      defaultContainer.read(settingsControllerProvider).mediaKindFilter,
      MediaKindFilter.all,
    );
    expect(
      defaultContainer.read(mediaKindFilterProvider),
      MediaKindFilter.all,
    );

    SharedPreferences.setMockInitialValues({'media_kind_filter': 'unexpected'});
    final unknownPrefs = await SharedPreferences.getInstance();
    final fallbackContainer = _createContainer(unknownPrefs);
    addTearDown(fallbackContainer.dispose);

    expect(
      fallbackContainer.read(mediaKindFilterProvider),
      MediaKindFilter.all,
    );
  });

  test('reads legacy image/video preferences and cycles all -> image -> video',
      () async {
    SharedPreferences.setMockInitialValues({'media_kind_filter': 'video'});
    final prefs = await SharedPreferences.getInstance();
    final first = _createContainer(prefs);

    expect(first.read(mediaKindFilterProvider), MediaKindFilter.video);

    final controller = first.read(mediaKindFilterProvider.notifier);
    controller.toggle();
    expect(first.read(mediaKindFilterProvider), MediaKindFilter.all);
    await Future<void>.delayed(Duration.zero);
    expect(prefs.getString('media_kind_filter'), 'all');

    controller.toggle();
    expect(first.read(mediaKindFilterProvider), MediaKindFilter.image);
    await Future<void>.delayed(Duration.zero);
    expect(prefs.getString('media_kind_filter'), 'image');

    controller.toggle();
    expect(first.read(mediaKindFilterProvider), MediaKindFilter.video);
    await Future<void>.delayed(Duration.zero);
    expect(prefs.getString('media_kind_filter'), 'video');

    controller.toggle();
    expect(first.read(mediaKindFilterProvider), MediaKindFilter.all);
    await Future<void>.delayed(Duration.zero);
    first.dispose();

    final restored = _createContainer(prefs);
    addTearDown(restored.dispose);
    expect(restored.read(mediaKindFilterProvider), MediaKindFilter.all);
  });

  test(
      'albumsProvider combines photos and videos in all mode and filters per mode',
      () async {
    final database = AppDatabase.memory();
    final mediaRepo = MediaRepository(database, VaultStorageService());
    final albumRepo = AlbumRepository(database);
    await mediaRepo.insert(
      _item(
        id: 'photo-old',
        isVideo: false,
        dateAdded: DateTime.utc(2026, 1, 1),
        rating: 2,
      ),
    );
    await mediaRepo.insert(
      _item(
        id: 'video-new',
        isVideo: true,
        dateAdded: DateTime.utc(2026, 1, 2),
        rating: 1,
      ),
    );

    try {
      SharedPreferences.setMockInitialValues({});
      final allPrefs = await SharedPreferences.getInstance();
      final allContainer = _createContainer(allPrefs, database: database);
      final allViews = await _readAlbums(allContainer);
      final allEntry = allViews.singleWhere(
        (view) => view.album.id == SystemAlbumIds.all,
      );
      expect(allEntry.count, 2);
      expect(allEntry.cover?.id, 'video-new');
      allContainer.dispose();

      SharedPreferences.setMockInitialValues({'media_kind_filter': 'image'});
      final imagePrefs = await SharedPreferences.getInstance();
      final imageContainer = _createContainer(imagePrefs, database: database);
      final imageViews = await _readAlbums(imageContainer);
      final imageEntry = imageViews.singleWhere(
        (view) => view.album.id == SystemAlbumIds.all,
      );
      expect(imageEntry.count, 1);
      expect(imageEntry.cover?.id, 'photo-old');
      imageContainer.dispose();

      final videoViews = await albumRepo
          .watchAlbumViewsReactive(
            isVideo: MediaKindFilter.video.isVideoFilter,
          )
          .first;
      final videoEntry = videoViews.singleWhere(
        (view) => view.album.id == SystemAlbumIds.all,
      );
      expect(videoEntry.count, 1);
      expect(videoEntry.cover?.id, 'video-new');
    } finally {
      await database.close();
    }
  });
}
