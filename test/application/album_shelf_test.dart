import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privi/application/providers.dart';
import 'package:privi/data/db/database.dart';
import 'package:privi/data/repositories/album_repository.dart';
import 'package:privi/data/repositories/media_repository.dart';
import 'package:privi/data/services/vault_storage_service.dart';
import 'package:privi/domain/models/media_item.dart';
import 'package:privi/domain/models/shelf_entry.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/open.dart';

ProviderContainer _createContainer(
  SharedPreferences preferences,
  AppDatabase database,
) {
  return ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      databaseProvider.overrideWithValue(database),
    ],
  );
}

Future<AlbumShelf> _readShelf(ProviderContainer container) async {
  final completer = Completer<AlbumShelf>();
  final sub = container.listen<AsyncValue<AlbumShelf>>(
    albumShelfProvider,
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
}) {
  return MediaItem(
    id: id,
    privatePath: isVideo ? '/vault/$id.mp4' : '/vault/$id.jpg',
    originalName: isVideo ? '$id.mp4' : '$id.jpg',
    mimeType: isVideo ? 'video/mp4' : 'image/jpeg',
    isVideo: isVideo,
    rating: 0,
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

  test('empty user albums stay visible on albumShelf across all media modes',
      () async {
    final database = AppDatabase.memory();
    final albumRepo = AlbumRepository(database);
    await albumRepo.createUserAlbum('Trip');

    try {
      for (final mode in ['image', 'video']) {
        SharedPreferences.setMockInitialValues({
          'media_kind_filter': mode,
        });
        final prefs = await SharedPreferences.getInstance();
        final container = _createContainer(prefs, database);
        try {
          final shelf = await _readShelf(container);
          final albums = shelf.entries.whereType<AlbumEntry>().toList();
          expect(albums.map((entry) => entry.view.album.name), ['Trip']);
          expect(albums.single.view.count, 0);
          expect(albums.single.view.totalCount, 0);
        } finally {
          container.dispose();
        }
      }
    } finally {
      await database.close();
    }
  });

  test('video-only album hides under photo filter while empty album stays',
      () async {
    final database = AppDatabase.memory();
    final albumRepo = AlbumRepository(database);
    final mediaRepo = MediaRepository(database, VaultStorageService());

    await albumRepo.createUserAlbum('Empty');
    final clips = await albumRepo.createUserAlbum('Clips');
    await mediaRepo.insert(
      _item(
        id: 'clip-1',
        isVideo: true,
        dateAdded: DateTime.utc(2026, 1, 2),
      ),
      userAlbumId: clips.id,
    );

    try {
      SharedPreferences.setMockInitialValues({'media_kind_filter': 'video'});
      final videoPrefs = await SharedPreferences.getInstance();
      final videoContainer = _createContainer(videoPrefs, database);
      try {
        final videoShelf = await _readShelf(videoContainer);
        final names = videoShelf.entries
            .whereType<AlbumEntry>()
            .map((entry) => entry.view.album.name)
            .toSet();
        expect(names, {'Empty', 'Clips'});
      } finally {
        videoContainer.dispose();
      }

      SharedPreferences.setMockInitialValues({'media_kind_filter': 'image'});
      final imagePrefs = await SharedPreferences.getInstance();
      final imageContainer = _createContainer(imagePrefs, database);
      try {
        final imageShelf = await _readShelf(imageContainer);
        final names = imageShelf.entries
            .whereType<AlbumEntry>()
            .map((entry) => entry.view.album.name)
            .toList();
        expect(names, ['Empty']);
      } finally {
        imageContainer.dispose();
      }
    } finally {
      await database.close();
    }
  });

  test('groups containing a newly created empty album remain visible',
      () async {
    final database = AppDatabase.memory();
    final albumRepo = AlbumRepository(database);
    final trip = await albumRepo.createUserAlbum('Trip');
    final group = await albumRepo.createGroup('Series');
    await albumRepo.addToGroup(trip.id, group.id);

    try {
      SharedPreferences.setMockInitialValues({'media_kind_filter': 'image'});
      final prefs = await SharedPreferences.getInstance();
      final container = _createContainer(prefs, database);
      try {
        final shelf = await _readShelf(container);
        final groups = shelf.entries.whereType<GroupEntry>().toList();
        expect(groups.map((entry) => entry.view.group.name), ['Series']);
        expect(
          groups.single.view.members.map((view) => view.album.name),
          ['Trip'],
        );
      } finally {
        container.dispose();
      }
    } finally {
      await database.close();
    }
  });
}
