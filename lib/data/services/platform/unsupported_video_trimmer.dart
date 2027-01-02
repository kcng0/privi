import '../../../application/platform/video_trimmer.dart';
import '../../../domain/models/trim_edit.dart';

/// Keeps trimming hidden on old Android versions, and on iOS until an
/// AVFoundation adapter is built and verified on a device.
final class UnsupportedVideoTrimmer implements VideoTrimmer {
  const UnsupportedVideoTrimmer();

  @override
  bool get supported => false;

  @override
  Future<TrimSourceInfo> inspect(String path) async =>
      const TrimSourceInfo(status: TrimSourceStatus.unsupportedVideo);

  @override
  Future<KeyframesAround> keyframesAround(
    String path,
    Duration position,
  ) async =>
      const KeyframesAround();

  @override
  Future<List<Duration>?> keyframesIn(
    String path,
    TrimRange window, {
    required int limit,
  }) async =>
      null;

  @override
  Future<void> closeSource() async {}

  @override
  Future<List<TrimmedFile>> export({
    required String path,
    required List<TrimOutputRequest> outputs,
    required TrimCancellation cancellation,
    void Function(double fraction)? onProgress,
  }) =>
      throw const TrimException(TrimFailure.failed, 'unsupported platform');
}
