import 'dart:ffi';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:privi/application/media/video_trim_controller.dart';
import 'package:privi/application/platform/vault_access.dart';
import 'package:privi/application/platform/vault_workflow.dart';
import 'package:privi/application/platform/video_trimmer.dart';
import 'package:privi/application/platform/visible_clip_library.dart';
import 'package:privi/data/db/database.dart';
import 'package:privi/data/repositories/media_repository.dart';
import 'package:privi/data/services/vault_storage_service.dart';
import 'package:privi/domain/models/media_item.dart';
import 'package:privi/domain/models/trim_edit.dart';
import 'package:sqlite3/open.dart';

import '../support/fake_video_trimmer.dart';

Duration _s(num seconds) => Duration(milliseconds: (seconds * 1000).round());

class _Storage extends VaultStorageService {
  _Storage(this.root);

  final Directory root;

  @override
  Future<Directory> ensureHiddenRoot() async => root;
}

class _Access implements VaultAccess {
  bool ready = true;

  @override
  bool get requiresUserGrant => true;

  @override
  Future<bool> isReady() async => ready;

  @override
  Future<void> openSettings() async {}
}

class _Workflow implements VaultWorkflow {
  @override
  Future<String?> ensureThumbnail(MediaItem item) async => '/thumb/${item.id}';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Gallery implements VisibleClipLibrary {
  final published = <String>[];
  final withdrawn = <String>[];
  final deleted = <String>[];
  int? failAt;
  bool allowDelete = true;

  @override
  Future<bool> publish({
    required String stagedPath,
    required String destination,
    required String mimeType,
    DateTime? dateTaken,
  }) async {
    if (published.length == failAt) return false;
    File(stagedPath).renameSync(destination);
    published.add(destination);
    return true;
  }

  @override
  Future<void> withdraw(String path) async {
    File(path).deleteSync();
    withdrawn.add(path);
  }

  @override
  Future<bool> deleteOriginal(String assetId) async {
    // The clips must already be safe when the original goes away.
    expect(published, isNotEmpty);
    expect(published.every((path) => File(path).existsSync()), isTrue);
    if (allowDelete) deleted.add(assetId);
    return allowDelete;
  }
}

class _FailingMedia extends MediaRepository {
  _FailingMedia(super.db, super.storage);

  @override
  Future<void> insertTrimmedClips({
    required String originalId,
    required List<MediaItem> clips,
    required bool replaceOriginal,
  }) =>
      throw StateError('injected database failure');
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

  late Directory temp;
  late Directory gallery;
  late Directory vault;
  late AppDatabase db;
  late _Storage storage;
  late MediaRepository media;
  late FakeVideoTrimmer trimmer;
  late _Gallery visible;
  late _Access access;
  late int visibleRefreshes;
  late MediaItem original;
  late TrimEdit edit;

  VideoTrimController controller({MediaRepository? repository}) =>
      VideoTrimController(
        trimmer: trimmer,
        visible: visible,
        storage: storage,
        media: repository ?? media,
        workflow: _Workflow(),
        access: access,
        onVisibleChanged: () async => visibleRefreshes++,
      );

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('privi-trim-');
    gallery = await Directory(p.join(temp.path, 'DCIM', 'Camera'))
        .create(recursive: true);
    vault = await Directory(p.join(temp.path, '.privateheart_vault')).create();
    db = AppDatabase.memory();
    storage = _Storage(vault);
    media = MediaRepository(db, storage);
    trimmer = FakeVideoTrimmer();
    visible = _Gallery();
    access = _Access();
    visibleRefreshes = 0;
    edit = TrimEdit.initial(_s(60)).splitAt(_s(20))!.setStart(_s(30))!;

    final file = File(p.join(vault.path, 'Camera', 'a_trip.mp4'));
    await file.create(recursive: true);
    await file.writeAsBytes([1, 2, 3]);
    original = MediaItem(
      id: 'original',
      privatePath: file.path,
      originalPath: p.join(gallery.path, 'trip.mp4'),
      originalName: 'trip.mp4',
      mimeType: 'video/mp4',
      isVideo: true,
      rating: 2,
      dateAdded: DateTime.utc(2026, 5),
      dateTaken: DateTime.utc(2025, 3),
      sizeBytes: 3,
      contentDigest: 'digest-of-the-original',
    );
    await media.insert(original);
    for (final album in ['trips', 'family']) {
      await db.into(db.albums).insert(
            AlbumsCompanion.insert(
              id: album,
              name: album,
              isSystem: false,
              createdAt: DateTime.utc(2026),
              coverMediaId: Value(album == 'trips' ? 'original' : null),
            ),
          );
      await db.addMembership(album, 'original', DateTime.utc(2026, 6));
    }
  });

  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  Future<TrimResult> export({
    TrimSource? source,
    bool separate = false,
    bool replace = false,
    MediaRepository? repository,
    TrimCancellation? cancellation,
  }) =>
      controller(repository: repository).export(
        source: source ?? VaultTrimSource(original),
        info: trimmer.info,
        edit: edit,
        separateFiles: separate,
        replaceOriginal: replace,
        cancellation: cancellation ?? TrimCancellation(),
      );

  List<String> filesUnder(Directory directory) => directory
      .listSync(recursive: true)
      .whereType<File>()
      .map((file) => p.relative(file.path, from: directory.path))
      .where((path) => !path.endsWith('.nomedia'))
      .toList()
    ..sort();

  Future<Set<String>> albumsOf(String id) async => {
        for (final row in await db.getAllMemberships())
          if (row.mediaId == id) row.albumId,
      };

  Matcher fails(TrimFailure failure) => throwsA(
        isA<TrimException>()
            .having((error) => error.failure, 'failure', failure),
      );

  group('Invisible', () {
    test('saving as new inherits metadata and leaves the original alone',
        () async {
      final result = await export();
      expect(result.original, TrimOriginalOutcome.kept);
      final clip = result.vaultClips.single;
      final stored = (await media.findById(clip.id))!;
      expect(stored.originalName, 'trip_trim.mp4');
      expect(stored.originalPath, p.join(gallery.path, 'trip_trim.mp4'));
      expect(stored.rating, 2);
      // Drift returns local DateTimes, so compare instants.
      expect(stored.dateTaken!.isAtSameMomentAs(original.dateTaken!), isTrue);
      expect(stored.dateAdded.isAtSameMomentAs(original.dateAdded), isTrue);
      expect(stored.durationMs, 50000);
      expect(stored.contentDigest, isNull);
      expect(clip.thumbnailPath, '/thumb/${clip.id}');
      expect(File(clip.privatePath).lengthSync(), 50000);
      expect(p.dirname(clip.privatePath), p.join(vault.path, 'Camera'));
      expect(await albumsOf(clip.id), {'trips', 'family'});

      expect((await media.findById('original'))!.isDeleted, isFalse);
      expect((await db.getAlbumById('trips'))!.coverMediaId, 'original');
      expect(filesUnder(vault), hasLength(2));
    });

    test('replacing moves the original to the recycle bin and hands on covers',
        () async {
      final result = await export(separate: true, replace: true);
      expect(result.original, TrimOriginalOutcome.replaced);
      expect(
        result.vaultClips.map((clip) => clip.originalName),
        ['trip_trim_1.mp4', 'trip_trim_2.mp4'],
      );
      expect((await media.findById('original'))!.isDeleted, isTrue);
      expect(File(original.privatePath).existsSync(), isTrue);
      expect(
        (await db.getAlbumById('trips'))!.coverMediaId,
        result.vaultClips.first.id,
      );
      expect((await db.getAlbumById('family'))!.coverMediaId, isNull);
      // Restoring brings it back into the same albums.
      expect(await albumsOf('original'), {'trips', 'family'});
    });

    test('a database failure removes the clips and keeps the original',
        () async {
      await expectLater(
        export(replace: true, repository: _FailingMedia(db, storage)),
        fails(TrimFailure.failed),
      );
      expect(filesUnder(vault), ['Camera/a_trip.mp4']);
      expect((await media.findById('original'))!.isDeleted, isFalse);
    });

    test('a clip that cannot be inserted rolls the whole replacement back',
        () async {
      await expectLater(
        media.insertTrimmedClips(
          originalId: 'original',
          clips: [original.copyWith(id: 'clip'), original],
          replaceOriginal: true,
        ),
        throwsA(anything),
      );
      expect(await media.findById('clip'), isNull);
      expect((await media.findById('original'))!.isDeleted, isFalse);
      expect((await db.getAlbumById('trips'))!.coverMediaId, 'original');
    });
  });

  group('before publishing', () {
    test('a failed export leaves nothing behind', () async {
      trimmer.exportError = const TrimException(TrimFailure.noSpace);
      await expectLater(export(replace: true), fails(TrimFailure.noSpace));
      expect(filesUnder(vault), ['Camera/a_trip.mp4']);
      expect((await media.findById('original'))!.isDeleted, isFalse);
    });

    test('a late cancel still wins over a finished export', () async {
      final cancellation = TrimCancellation()..cancel();
      await expectLater(
        export(replace: true, cancellation: cancellation),
        fails(TrimFailure.cancelled),
      );
      expect(filesUnder(vault), ['Camera/a_trip.mp4']);
      expect((await media.findById('original'))!.isDeleted, isFalse);
    });

    test('missing storage access stops before the export', () async {
      access.ready = false;
      await expectLater(export(), fails(TrimFailure.needStorageAccess));
      expect(trimmer.exported, isEmpty);
    });
  });

  group('Visible', () {
    late VisibleTrimSource source;

    setUp(() {
      final file = File(p.join(gallery.path, 'beach.mp4'))
        ..writeAsBytesSync([1]);
      source = VisibleTrimSource(
        assetId: '42',
        path: file.path,
        name: 'beach.mp4',
      );
    });

    test('names avoid existing files and the paths of hidden videos', () async {
      File(p.join(gallery.path, 'beach_trim_1.mp4')).writeAsBytesSync([1]);
      await media.insert(
        original.copyWith(
          id: 'hidden',
          privatePath: '${original.privatePath}.hidden',
          originalPath: p.join(gallery.path, 'Beach_trim.mp4'),
        ),
      );
      await export(source: source);
      expect(visible.published, [p.join(gallery.path, 'beach_trim_2.mp4')]);
      expect(visible.deleted, isEmpty);
      expect(visibleRefreshes, 1);
      expect(filesUnder(vault), ['Camera/a_trip.mp4']);
    });

    test('trimming a trimmed video does not stack the suffix', () async {
      final again = File(p.join(gallery.path, 'beach_trim_1.mp4'))
        ..writeAsBytesSync([1]);
      await export(
        source: VisibleTrimSource(
          assetId: '43',
          path: again.path,
          name: 'beach_trim_1.mp4',
        ),
      );
      expect(visible.published, [p.join(gallery.path, 'beach_trim.mp4')]);
    });

    test('the original is deleted after every clip is published', () async {
      final result =
          await export(source: source, separate: true, replace: true);
      expect(result.original, TrimOriginalOutcome.replaced);
      expect(result.clipCount, 2);
      expect(visible.deleted, ['42']);
    });

    test('declining the system prompt keeps both videos', () async {
      visible.allowDelete = false;
      final result = await export(source: source, replace: true);
      expect(result.original, TrimOriginalOutcome.couldNotRemove);
      expect(File(source.path).existsSync(), isTrue);
      expect(File(visible.published.single).existsSync(), isTrue);
    });

    test('a clip the gallery rejects takes back the earlier ones', () async {
      visible.failAt = 1;
      await expectLater(
        export(source: source, separate: true, replace: true),
        fails(TrimFailure.failed),
      );
      expect(visible.withdrawn, visible.published);
      expect(visible.deleted, isEmpty);
      expect(filesUnder(gallery), ['beach.mp4']);
      expect(filesUnder(vault), ['Camera/a_trip.mp4']);
    });
  });
}
