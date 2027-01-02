import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../application/platform/visible_clip_library.dart';
import '../media_rename_service.dart';
import '../media_store_service.dart';

/// MediaStore-backed gallery, reusing the verified unhide move.
final class AndroidVisibleClipLibrary implements VisibleClipLibrary {
  AndroidVisibleClipLibrary({
    required MediaStoreService mediaStore,
    MediaRenameService? renamer,
  })  : _mediaStore = mediaStore,
        _renamer = renamer ?? MediaRenameService();

  final MediaStoreService _mediaStore;
  final MediaRenameService _renamer;

  @override
  Future<bool> publish({
    required String stagedPath,
    required String destination,
    required String mimeType,
    DateTime? dateTaken,
  }) async {
    final takenSec =
        dateTaken == null ? null : dateTaken.millisecondsSinceEpoch ~/ 1000;
    final moved = await _renamer.unhideFromVault(
      path: stagedPath,
      newPath: destination,
      mimeType: mimeType,
      dateTakenSec: takenSec,
      dateAddedSec: takenSec,
    );
    if (!moved.ok) {
      debugPrint('publish trimmed clip: ${moved.error}');
      return false;
    }
    if (await _indexed(destination)) return true;
    await withdraw(destination);
    return false;
  }

  /// Some devices finish the scan shortly after the move returns.
  Future<bool> _indexed(String path) async {
    for (var attempt = 0; attempt < 10; attempt++) {
      if (await _mediaStore.isIndexed(path, isVideo: true)) return true;
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    return false;
  }

  @override
  Future<void> withdraw(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
    await _mediaStore.purgePath(path);
  }

  @override
  Future<bool> deleteOriginal(String assetId) async {
    final deleted = await PhotoManager.editor.deleteWithIds([assetId]);
    return deleted.contains(assetId);
  }
}
