import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privi/application/media/video_cover_service.dart';
import 'package:privi/data/db/database.dart';
import 'package:privi/data/repositories/album_repository.dart';
import 'package:privi/data/repositories/media_repository.dart';
import 'package:privi/data/services/vault_storage_service.dart';
import 'package:privi/domain/models/album.dart';
import 'package:privi/domain/models/media_item.dart';
import 'package:sqlite3/open.dart';

class _TempVaultStorageService extends VaultStorageService {
  _TempVaultStorageService(this._dir) : super(initializeSharedRoot: false);

  final Directory _dir;

  @override
  Future<Directory> ensureVault() async {
    if (!await _dir.exists()) await _dir.create(recursive: true);
    return _dir;
  }
}

Uint8List _minimalJpegBytes({required int width, required int height}) {
  final header = [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x04, 0x00, 0x00];
  final sof = [0xFF, 0xC0, 0x00, 0x0B, 0x08];
  final dims = [(height >> 8) & 0xFF, height & 0xFF, (width >> 8) & 0xFF];
  final tail = [width & 0xFF, 0x01, 0x01, 0x11, 0x00, 0xFF, 0xD9];
  return Uint8List.fromList([...header, ...sof, ...dims, ...tail]);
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

  late Directory tempDir;
  late AppDatabase db;
  late AlbumRepository albums;
  late MediaRepository media;
  late VideoCoverService service;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('privi_video_cover_test_');
    db = AppDatabase.memory();
    final storage = _TempVaultStorageService(tempDir);
    albums = AlbumRepository(db);
    media = MediaRepository(db, storage);
    service = VideoCoverService(storage: storage, media: media, albums: albums);
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  MediaItem sampleVideo() => MediaItem(
        id: 'vid-1',
        privatePath: '/vault/sample_clip.mp4',
        originalName: 'sample_clip.mp4',
        mimeType: 'video/mp4',
        isVideo: true,
        rating: 0,
        dateAdded: DateTime.utc(2026, 1, 1),
        sizeBytes: 1024,
      );

  test('parseJpegDimensions parses SOF0 header and rejects invalid bytes', () {
    final valid = _minimalJpegBytes(width: 1280, height: 720);
    expect(parseJpegDimensions(valid), (1280, 720));
    expect(parseJpegDimensions(Uint8List.fromList([1, 2, 3])), isNull);
  });

  test('saves frame to user album and sets cover across filters', () async {
    final album = await albums.createUserAlbum('Trips');
    final video = sampleVideo();
    await media.insert(video, userAlbumId: album.id);
    final frameBytes = _minimalJpegBytes(width: 720, height: 1280);

    final cover = await service.saveFrameAsAlbumCover(
      albumId: album.id,
      sourceVideo: video,
      position: const Duration(minutes: 1, seconds: 5),
      frameBytes: frameBytes,
      now: DateTime.utc(2026, 2, 3, 4, 5),
    );

    expect(cover.isVideo, isFalse);
    expect(cover.mimeType, 'image/jpeg');
    expect(cover.originalName, 'sample_clip_cover_01m05s.jpg');
    expect(cover.width, 720);
    expect(cover.height, 1280);
    expect(cover.contentDigest, sha256.convert(frameBytes).toString());
    expect(File(cover.privatePath).readAsBytesSync(), frameBytes);

    expect(await db.hasMembership(album.id, cover.id), isTrue);
    expect((await db.getAlbumById(album.id))?.coverMediaId, cover.id);

    for (final filter in <bool?>[null, false, true]) {
      final views = await albums.watchAlbumViewsReactive(isVideo: filter).first;
      final view = views.singleWhere((v) => v.album.id == album.id);
      expect(view.cover?.id, cover.id, reason: 'filter=$filter');
    }
  });

  test('saves frame with heart rating to favorites album', () async {
    final video = sampleVideo().copyWith(rating: 2);
    await media.insert(video);
    final frameBytes = _minimalJpegBytes(width: 640, height: 480);

    final cover = await service.saveFrameAsAlbumCover(
      albumId: SystemAlbumIds.favorites,
      sourceVideo: video,
      position: const Duration(seconds: 9),
      frameBytes: frameBytes,
    );

    expect(cover.rating, 1);
    expect(
      (await db.getAlbumById(SystemAlbumIds.favorites))?.coverMediaId,
      cover.id,
    );
    final views = await albums.watchAlbumViewsReactive(isVideo: true).first;
    final favView = views.singleWhere(
      (v) => v.album.id == SystemAlbumIds.favorites,
    );
    expect(favView.cover?.id, cover.id);
  });

  test('rejects unsupported system albums and missing album ids', () async {
    final bytes = _minimalJpegBytes(width: 320, height: 240);
    await expectLater(
      service.saveFrameAsAlbumCover(
        albumId: SystemAlbumIds.all,
        sourceVideo: sampleVideo(),
        position: Duration.zero,
        frameBytes: bytes,
      ),
      throwsArgumentError,
    );
    await expectLater(
      service.saveFrameAsAlbumCover(
        albumId: SystemAlbumIds.recycle,
        sourceVideo: sampleVideo(),
        position: Duration.zero,
        frameBytes: bytes,
      ),
      throwsArgumentError,
    );
    await expectLater(
      service.saveFrameAsAlbumCover(
        albumId: 'missing-album',
        sourceVideo: sampleVideo(),
        position: Duration.zero,
        frameBytes: bytes,
      ),
      throwsStateError,
    );
    expect(tempDir.listSync(), isEmpty);
  });
}
