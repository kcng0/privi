import 'package:flutter/foundation.dart';

import '../../domain/models/trim_edit.dart';

enum TrimSourceStatus {
  supported,
  unsupportedVideo,
  unsupportedAudio,
  unreadable,
}

/// What the platform can copy from one video without re-encoding.
@immutable
class TrimSourceInfo {
  const TrimSourceInfo({
    required this.status,
    this.duration = Duration.zero,
    this.sizeBytes = 0,
    this.audioTracks = 0,
    this.aspectRatio,
    this.extension = '.mp4',
    this.mimeType = 'video/mp4',
  });

  final TrimSourceStatus status;
  final Duration duration;
  final int sizeBytes;
  final int audioTracks;

  /// The shape a copied picture is shown in, or null when unknown.
  final double? aspectRatio;

  /// Container written for this source, which can differ from the source's.
  final String extension;
  final String mimeType;
}

enum TrimFailure {
  cancelled,
  noSpace,
  tooLarge,
  needStorageAccess,
  failed,
}

class TrimException implements Exception {
  const TrimException(this.failure, [this.detail]);

  final TrimFailure failure;
  final String? detail;

  @override
  String toString() => 'TrimException(${failure.name}: $detail)';
}

@immutable
class TrimOutputRequest {
  const TrimOutputRequest({required this.path, required this.ranges});

  final String path;
  final List<TrimRange> ranges;
}

/// A finished file that the platform reopened and verified.
@immutable
class TrimmedFile {
  const TrimmedFile({
    required this.path,
    required this.sizeBytes,
    required this.duration,
  });

  final String path;
  final int sizeBytes;
  final Duration duration;
}

/// Lets the UI stop a running export.
class TrimCancellation {
  bool _cancelled = false;
  VoidCallback? _onCancel;

  bool get isCancelled => _cancelled;

  /// Called by the running export; invoked at once when already cancelled.
  void attach(VoidCallback onCancel) {
    _onCancel = onCancel;
    if (_cancelled) onCancel();
  }

  void detach() => _onCancel = null;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _onCancel?.call();
  }
}

/// Lossless trimming seam. Implementations read the source and write new
/// files; they must never modify, move, or delete the source.
abstract interface class VideoTrimmer {
  bool get supported;

  Future<TrimSourceInfo> inspect(String path);

  Future<KeyframesAround> keyframesAround(String path, Duration position);

  /// Keyframes in a window, or null when there are more than [limit].
  Future<List<Duration>?> keyframesIn(
    String path,
    TrimRange window, {
    required int limit,
  });

  /// Releases the source kept open for keyframe lookups.
  Future<void> closeSource();

  /// Writes every output or none. Throws [TrimException] on failure, after
  /// removing what it wrote.
  Future<List<TrimmedFile>> export({
    required String path,
    required List<TrimOutputRequest> outputs,
    required TrimCancellation cancellation,
    void Function(double fraction)? onProgress,
  });
}
