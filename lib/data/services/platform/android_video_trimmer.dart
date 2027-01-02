import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../application/platform/video_trimmer.dart';
import '../../../domain/models/trim_edit.dart';

/// MediaExtractor and MediaMuxer behind `VideoTrimHandler.kt`.
final class AndroidVideoTrimmer implements VideoTrimmer {
  AndroidVideoTrimmer() {
    _channel.setMethodCallHandler(_onNativeCall);
  }

  static const _channel = MethodChannel('com.privi.app/video_trim');
  static int _nextJob = 0;

  /// Whether this Android version reads and writes video timing correctly.
  static Future<bool> isSupported() async {
    try {
      return await _channel.invokeMethod<bool>('isSupported') ?? false;
    } catch (error) {
      debugPrint('video trimming unavailable: $error');
      return false;
    }
  }

  final _progress = <String, void Function(double)>{};

  Future<void> _onNativeCall(MethodCall call) async {
    if (call.method != 'progress') return;
    final arguments = call.arguments as Map<Object?, Object?>;
    _progress[arguments['jobId']]
        ?.call((arguments['fraction']! as num).toDouble());
  }

  @override
  bool get supported => true;

  @override
  Future<TrimSourceInfo> inspect(String path) async {
    final raw = (await _channel
        .invokeMapMethod<String, Object?>('inspect', {'path': path}))!;
    final sizeBytes = raw['sizeBytes']! as int;
    if (raw['status'] != 'supported') {
      return TrimSourceInfo(
        status: switch (raw['status']) {
          'unsupported_video' => TrimSourceStatus.unsupportedVideo,
          'unsupported_audio' => TrimSourceStatus.unsupportedAudio,
          _ => TrimSourceStatus.unreadable,
        },
        sizeBytes: sizeBytes,
      );
    }
    return TrimSourceInfo(
      status: TrimSourceStatus.supported,
      duration: _micros(raw['durationUs'])!,
      sizeBytes: sizeBytes,
      audioTracks: raw['audioTracks']! as int,
      aspectRatio: (raw['aspectRatio'] as num?)?.toDouble(),
      extension: raw['extension']! as String,
      mimeType: raw['mimeType']! as String,
    );
  }

  @override
  Future<KeyframesAround> keyframesAround(
    String path,
    Duration position,
  ) async {
    final raw = (await _channel.invokeMapMethod<String, Object?>(
      'keyframesAround',
      {'path': path, 'timeUs': position.inMicroseconds},
    ))!;
    return KeyframesAround(
      at: _micros(raw['at']),
      previous: _micros(raw['previous']),
      next: _micros(raw['next']),
    );
  }

  @override
  Future<List<Duration>?> keyframesIn(
    String path,
    TrimRange window, {
    required int limit,
  }) async {
    final raw = await _channel.invokeListMethod<Object?>('keyframesIn', {
      'path': path,
      'fromUs': window.start.inMicroseconds,
      'toUs': window.end.inMicroseconds,
      'limit': limit,
    });
    return raw?.map((time) => _micros(time)!).toList(growable: false);
  }

  @override
  Future<void> closeSource() => _channel.invokeMethod<void>('closeSource');

  @override
  Future<List<TrimmedFile>> export({
    required String path,
    required List<TrimOutputRequest> outputs,
    required TrimCancellation cancellation,
    void Function(double fraction)? onProgress,
  }) async {
    final job = 'trim-${_nextJob++}';
    if (onProgress != null) _progress[job] = onProgress;
    try {
      final running = _channel.invokeListMethod<Object?>('export', {
        'jobId': job,
        'path': path,
        'outputs': [
          for (final output in outputs)
            {
              'path': output.path,
              'rangesUs': [
                for (final range in output.ranges)
                  [range.start.inMicroseconds, range.end.inMicroseconds],
              ],
            },
        ],
      });
      // The export message is queued first, so the job exists when cancelled.
      cancellation.attach(
        () => _channel.invokeMethod<void>('cancel', {'jobId': job}).ignore(),
      );
      return [
        for (final entry in (await running)!.cast<Map<Object?, Object?>>())
          TrimmedFile(
            path: entry['path']! as String,
            sizeBytes: entry['sizeBytes']! as int,
            duration: _micros(entry['durationUs'])!,
          ),
      ];
    } on PlatformException catch (error) {
      throw TrimException(
        switch (error.code) {
          'cancelled' => TrimFailure.cancelled,
          'no_space' => TrimFailure.noSpace,
          'too_large' => TrimFailure.tooLarge,
          _ => TrimFailure.failed,
        },
        '${error.code}: ${error.message}',
      );
    } finally {
      cancellation.detach();
      _progress.remove(job);
    }
  }

  static Duration? _micros(Object? value) =>
      value == null ? null : Duration(microseconds: (value as num).toInt());
}
