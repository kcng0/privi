import 'dart:async';
import 'dart:io';

import 'package:privi/application/platform/video_trimmer.dart';
import 'package:privi/domain/models/trim_edit.dart';

/// Writes one byte per kept millisecond, so a test can tell clips apart.
class FakeVideoTrimmer implements VideoTrimmer {
  FakeVideoTrimmer({
    this.info = const TrimSourceInfo(
      status: TrimSourceStatus.supported,
      duration: Duration(seconds: 60),
      sizeBytes: 60000,
      audioTracks: 1,
    ),
    this.keyframes = const [
      Duration.zero,
      Duration(seconds: 10),
      Duration(seconds: 20),
      Duration(seconds: 30),
      Duration(seconds: 40),
      Duration(seconds: 50),
    ],
    this.supported = true,
  });

  @override
  final bool supported;
  TrimSourceInfo info;
  final List<Duration> keyframes;
  Object? exportError;

  /// Holds a running export until completed.
  Completer<void>? exportGate;
  List<TrimOutputRequest> exported = const [];
  int closeCalls = 0;

  @override
  Future<TrimSourceInfo> inspect(String path) async => info;

  @override
  Future<KeyframesAround> keyframesAround(
    String path,
    Duration position,
  ) async =>
      KeyframesAround(
        at: keyframes.contains(position) ? position : null,
        previous: keyframes.where((time) => time < position).lastOrNull,
        next: keyframes.where((time) => time > position).firstOrNull,
      );

  @override
  Future<List<Duration>?> keyframesIn(
    String path,
    TrimRange window, {
    required int limit,
  }) async =>
      keyframes
          .where((time) => time >= window.start && time <= window.end)
          .toList();

  @override
  Future<void> closeSource() async => closeCalls++;

  @override
  Future<List<TrimmedFile>> export({
    required String path,
    required List<TrimOutputRequest> outputs,
    required TrimCancellation cancellation,
    void Function(double fraction)? onProgress,
  }) async {
    exported = outputs;
    onProgress?.call(0.5);
    final gate = exportGate;
    if (gate != null) {
      cancellation.attach(() {
        if (!gate.isCompleted) {
          gate.completeError(const TrimException(TrimFailure.cancelled));
        }
      });
      await gate.future;
    }
    if (exportError case final error?) throw error;
    final files = <TrimmedFile>[];
    for (final output in outputs) {
      final length =
          output.ranges.fold(Duration.zero, (sum, range) => sum + range.length);
      final bytes = List.filled(length.inMilliseconds, 7);
      File(output.path).writeAsBytesSync(bytes);
      files.add(
        TrimmedFile(
          path: output.path,
          sizeBytes: bytes.length,
          duration: length,
        ),
      );
    }
    return files;
  }
}
