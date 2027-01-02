import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../data/repositories/media_repository.dart';
import '../../data/services/gallery_service.dart';
import '../../data/services/hide_naming.dart';
import '../../data/services/vault_storage_service.dart';
import '../../domain/models/media_item.dart';
import '../../domain/models/trim_edit.dart';
import '../import/import_controller.dart';
import '../platform/vault_access.dart';
import '../platform/vault_workflow.dart';
import '../platform/video_trimmer.dart';
import '../platform/visible_clip_library.dart';
import '../providers.dart';

/// The video being trimmed, and where its clips belong.
@immutable
sealed class TrimSource {
  const TrimSource();

  String get path;
  String get name;
}

final class VaultTrimSource extends TrimSource {
  const VaultTrimSource(this.item);

  final MediaItem item;

  @override
  String get path => item.privatePath;

  @override
  String get name => item.originalName;
}

final class VisibleTrimSource extends TrimSource {
  const VisibleTrimSource({
    required this.assetId,
    required this.path,
    required this.name,
    this.dateTaken,
  });

  final String assetId;
  @override
  final String path;
  @override
  final String name;
  final DateTime? dateTaken;
}

enum TrimOriginalOutcome {
  /// Saving as new was requested.
  kept,
  replaced,

  /// Replacing was requested, but the original could not be deleted or the
  /// user declined. The clips and the original both exist.
  couldNotRemove,
}

@immutable
class TrimResult {
  const TrimResult({
    required this.clipCount,
    required this.original,
    this.vaultClips = const [],
  });

  final int clipCount;
  final TrimOriginalOutcome original;

  /// Stored clips in order. Empty for Visible videos.
  final List<MediaItem> vaultClips;
}

/// Sole owner of a trim from export to the final library state.
///
/// Order matters: export to staging, verify, publish every clip, and only
/// then touch the original. Any earlier failure leaves the original and the
/// library as they were.
class VideoTrimController {
  VideoTrimController({
    required VideoTrimmer trimmer,
    required VisibleClipLibrary visible,
    required VaultStorageService storage,
    required MediaRepository media,
    required VaultWorkflow workflow,
    required VaultAccess access,
    required Future<void> Function() onVisibleChanged,
    Uuid uuid = const Uuid(),
  })  : _trimmer = trimmer,
        _visible = visible,
        _storage = storage,
        _media = media,
        _workflow = workflow,
        _access = access,
        _onVisibleChanged = onVisibleChanged,
        _uuid = uuid;

  final VideoTrimmer _trimmer;
  final VisibleClipLibrary _visible;
  final VaultStorageService _storage;
  final MediaRepository _media;
  final VaultWorkflow _workflow;
  final VaultAccess _access;
  final Future<void> Function() _onVisibleChanged;
  final Uuid _uuid;

  /// Throws [TrimException]. [onPublishing] marks the point after which the
  /// work can no longer be cancelled.
  Future<TrimResult> export({
    required TrimSource source,
    required TrimSourceInfo info,
    required TrimEdit edit,
    required bool separateFiles,
    required bool replaceOriginal,
    required TrimCancellation cancellation,
    void Function(double fraction)? onProgress,
    VoidCallback? onPublishing,
  }) async {
    if (!await _access.isReady()) {
      throw const TrimException(TrimFailure.needStorageAccess);
    }
    final outputs = separateFiles
        ? [
            for (final range in edit.keptRanges) [range],
          ]
        : [edit.mergedRanges];
    final staged = <_StagedClip>[
      for (final _ in outputs) await _stage(),
    ];
    try {
      final files = await _trimmer.export(
        path: source.path,
        outputs: [
          for (final (index, ranges) in outputs.indexed)
            TrimOutputRequest(path: staged[index].file.path, ranges: ranges),
        ],
        cancellation: cancellation,
        onProgress: onProgress,
      );
      if (cancellation.isCancelled) {
        throw const TrimException(TrimFailure.cancelled);
      }
      onPublishing?.call();
      return switch (source) {
        VaultTrimSource(:final item) =>
          await _storeInVault(item, info, staged, files, replaceOriginal),
        VisibleTrimSource() =>
          await _publishVisible(source, info, staged, replaceOriginal),
      };
    } on TrimException {
      rethrow;
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        TrimException(TrimFailure.failed, '$error'),
        stackTrace,
      );
    } finally {
      for (final clip in staged) {
        await _deleteQuietly(clip.file);
      }
    }
  }

  Future<_StagedClip> _stage() async {
    final id = _uuid.v4();
    return _StagedClip(id, await _storage.trimStagingFileFor(id));
  }

  Future<TrimResult> _storeInVault(
    MediaItem original,
    TrimSourceInfo info,
    List<_StagedClip> staged,
    List<TrimmedFile> files,
    bool replaceOriginal,
  ) async {
    final originalPath = original.originalPath;
    final directory = originalPath == null ? null : p.dirname(originalPath);
    final names = await _clipNames(
      directory: directory,
      originalName: original.originalName,
      extension: info.extension,
      count: staged.length,
    );
    final folder = HideNaming.vaultMirrorFolder(original.privatePath) ??
        (directory == null ? null : p.basename(directory));
    final placed = <File>[];
    final clips = <MediaItem>[];
    try {
      for (final (index, clip) in staged.indexed) {
        final destination = await _storage.hiddenDestPath(
          id: clip.id,
          originalName: names[index],
          sourceFolder: folder,
        );
        if (await File(destination).exists()) {
          throw StateError('Vault destination already exists');
        }
        placed.add(await clip.file.rename(destination));
        clips.add(
          MediaItem(
            id: clip.id,
            privatePath: destination,
            originalPath:
                directory == null ? null : p.join(directory, names[index]),
            originalName: names[index],
            mimeType: info.mimeType,
            isVideo: true,
            width: original.width,
            height: original.height,
            durationMs: files[index].duration.inMilliseconds,
            rating: original.rating,
            dateAdded: original.dateAdded,
            dateTaken: original.dateTaken,
            sizeBytes: files[index].sizeBytes,
          ),
        );
      }
      await _media.insertTrimmedClips(
        originalId: original.id,
        clips: clips,
        replaceOriginal: replaceOriginal,
      );
    } catch (_) {
      for (final file in placed) {
        await _deleteQuietly(file);
      }
      rethrow;
    }
    return TrimResult(
      clipCount: clips.length,
      original: replaceOriginal
          ? TrimOriginalOutcome.replaced
          : TrimOriginalOutcome.kept,
      vaultClips: [for (final clip in clips) await _withThumbnail(clip)],
    );
  }

  /// Launch maintenance repairs a missing poster, so it cannot fail a trim.
  Future<MediaItem> _withThumbnail(MediaItem clip) async {
    try {
      final thumbnail = await _workflow.ensureThumbnail(clip);
      return clip.copyWith(thumbnailPath: thumbnail);
    } catch (error) {
      debugPrint('trimmed clip thumbnail: $error');
      return clip;
    }
  }

  Future<TrimResult> _publishVisible(
    VisibleTrimSource source,
    TrimSourceInfo info,
    List<_StagedClip> staged,
    bool replaceOriginal,
  ) async {
    final directory = p.dirname(source.path);
    final names = await _clipNames(
      directory: directory,
      originalName: source.name,
      extension: info.extension,
      count: staged.length,
    );
    final published = <String>[];
    try {
      for (final (index, clip) in staged.indexed) {
        final destination = p.join(directory, names[index]);
        final ok = await _visible.publish(
          stagedPath: clip.file.path,
          destination: destination,
          mimeType: info.mimeType,
          dateTaken: source.dateTaken,
        );
        if (!ok) throw StateError('The gallery did not accept a clip');
        published.add(destination);
      }
    } catch (_) {
      for (final path in published) {
        try {
          await _visible.withdraw(path);
        } catch (error) {
          debugPrint('withdraw trimmed clip: $error');
        }
      }
      rethrow;
    }
    var outcome = TrimOriginalOutcome.kept;
    if (replaceOriginal) {
      var removed = false;
      try {
        removed = await _visible.deleteOriginal(source.assetId);
      } catch (error) {
        debugPrint('delete trimmed original: $error');
      }
      outcome = removed
          ? TrimOriginalOutcome.replaced
          : TrimOriginalOutcome.couldNotRemove;
    }
    await _onVisibleChanged();
    return TrimResult(clipCount: published.length, original: outcome);
  }

  /// Free names for every clip, for example `holiday_trim_1.mp4`.
  ///
  /// A hidden video reserves its original path: Visible leaves out gallery
  /// files with that path, and unhiding needs it back.
  Future<List<String>> _clipNames({
    required String? directory,
    required String originalName,
    required String extension,
    required int count,
  }) async {
    final reserved = {
      for (final path in await _media.listActiveOriginalPaths())
        VisibleLibraryState.originalPathKey(path),
    };
    Future<bool> taken(String name) async {
      if (directory == null) return false;
      final path = p.join(directory, name);
      return reserved.contains(VisibleLibraryState.originalPathKey(path)) ||
          await File(path).exists();
    }

    final stem = p
        .basenameWithoutExtension(originalName)
        .replaceFirst(RegExp(r'_trim(_\d+)?$'), '');
    final names = <String>[];
    if (count == 1 && !await taken('${stem}_trim$extension')) {
      return ['${stem}_trim$extension'];
    }
    for (var number = 1; names.length < count; number++) {
      final name = '${stem}_trim_$number$extension';
      if (!await taken(name)) names.add(name);
    }
    return names;
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (error) {
      // Launch maintenance clears staging again.
      debugPrint('delete trim file: $error');
    }
  }
}

@immutable
class _StagedClip {
  const _StagedClip(this.id, this.file);

  final String id;
  final File file;
}

final videoTrimControllerProvider = Provider<VideoTrimController>((ref) {
  return VideoTrimController(
    trimmer: ref.watch(videoTrimmerProvider),
    visible: ref.watch(visibleClipLibraryProvider),
    storage: ref.watch(vaultStorageProvider),
    media: ref.watch(mediaRepositoryProvider),
    workflow: ref.watch(importServiceProvider),
    access: ref.watch(vaultAccessProvider),
    onVisibleChanged: () =>
        ref.read(importControllerProvider.notifier).refreshVisibleAfterReveal(),
  );
});
