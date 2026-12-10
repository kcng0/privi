import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../data/repositories/album_repository.dart';
import '../../data/repositories/media_repository.dart';
import '../../data/services/vault_storage_service.dart';
import '../../domain/models/album.dart';
import '../../domain/models/media_item.dart';

/// Parses pixel `(width, height)` from a JPEG byte buffer (`SOF0`/`SOF1`/`SOF2`).
(int, int)? parseJpegDimensions(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) {
    return null;
  }
  var offset = 2;
  while (offset + 1 < bytes.length) {
    if (bytes[offset] != 0xFF) {
      offset++;
      continue;
    }
    while (offset < bytes.length && bytes[offset] == 0xFF) {
      offset++;
    }
    if (offset >= bytes.length) break;
    final marker = bytes[offset++];
    if (marker == 0xD9 || marker == 0xDA) break;
    if (marker == 0x00 || (marker >= 0xD0 && marker <= 0xD7)) {
      continue;
    }
    if (offset + 1 >= bytes.length) break;
    final segmentLength = (bytes[offset] << 8) | bytes[offset + 1];
    if (segmentLength < 2 || offset + segmentLength > bytes.length) break;
    final isSof = marker == 0xC0 || marker == 0xC1 || marker == 0xC2;
    if (isSof && segmentLength >= 7) {
      final height = (bytes[offset + 3] << 8) | bytes[offset + 4];
      final width = (bytes[offset + 5] << 8) | bytes[offset + 6];
      if (width > 0 && height > 0) return (width, height);
      return null;
    }
    offset += segmentLength;
  }
  return null;
}

/// Saves a captured video frame into an album, then pins it as the cover.
class VideoCoverService {
  VideoCoverService({
    required VaultStorageService storage,
    required MediaRepository media,
    required AlbumRepository albums,
    Uuid? uuid,
  })  : _storage = storage,
        _media = media,
        _albums = albums,
        _uuid = uuid ?? const Uuid();

  final VaultStorageService _storage;
  final MediaRepository _media;
  final AlbumRepository _albums;
  final Uuid _uuid;

  Future<MediaItem> saveFrameAsAlbumCover({
    required String albumId,
    required MediaItem sourceVideo,
    required Duration position,
    required Uint8List frameBytes,
    DateTime? now,
  }) async {
    if (frameBytes.isEmpty) {
      throw ArgumentError.value(frameBytes, 'frameBytes', 'Empty frame bytes');
    }
    if (albumId == SystemAlbumIds.all || albumId == SystemAlbumIds.recycle) {
      throw ArgumentError.value(
        albumId,
        'albumId',
        'System album does not support custom covers',
      );
    }
    final album = await _albums.getById(albumId);
    if (album == null) {
      throw StateError('Album not found: $albumId');
    }

    final id = _uuid.v4();
    final originalName = _coverFileName(sourceVideo.originalName, position);
    final savedFile = await _writeCoverFile(
      id: id,
      originalName: originalName,
      albumName: album.name,
      bytes: frameBytes,
    );

    final nowUtc = (now ?? DateTime.now()).toUtc();
    final isFavorites = albumId == SystemAlbumIds.favorites;
    final dimensions = parseJpegDimensions(frameBytes);
    final item = MediaItem(
      id: id,
      privatePath: savedFile.path,
      originalName: originalName,
      mimeType: 'image/jpeg',
      isVideo: false,
      width: dimensions?.$1,
      height: dimensions?.$2,
      rating: isFavorites ? 1 : 0,
      dateAdded: nowUtc,
      dateTaken: nowUtc,
      sizeBytes: frameBytes.length,
      contentDigest: sha256.convert(frameBytes).toString(),
    );

    try {
      await _media.insert(item, userAlbumId: isFavorites ? null : albumId);
      await _albums.setCover(albumId, item.id);
    } catch (_) {
      try {
        if (await savedFile.exists()) await savedFile.delete();
      } catch (_) {}
      rethrow;
    }
    return item;
  }

  String _coverFileName(String sourceName, Duration position) {
    final rawStem = p.basenameWithoutExtension(sourceName).trim();
    final stem = rawStem.isEmpty ? 'video' : rawStem;
    final clampedSeconds = position.isNegative ? 0 : position.inSeconds;
    final minutes = (clampedSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (clampedSeconds % 60).toString().padLeft(2, '0');
    return '${stem}_cover_${minutes}m${seconds}s.jpg';
  }

  Future<File> _writeCoverFile({
    required String id,
    required String originalName,
    required String albumName,
    required Uint8List bytes,
  }) async {
    if (_storage.initializeSharedRoot) {
      try {
        final destPath = await _storage.hiddenDestPath(
          id: id,
          originalName: originalName,
          sourceFolder: albumName,
        );
        final file = File(destPath);
        await file.writeAsBytes(bytes, flush: true);
        return file;
      } catch (_) {
        // Fall back to app-private storage if shared root is unavailable.
      }
    }
    return _storage.writeBytesIntoVault(
      bytes: bytes,
      id: id,
      extension: '.jpg',
    );
  }
}
