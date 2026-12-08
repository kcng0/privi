import 'package:flutter/services.dart';

class VideoFrameService {
  static const _channel = MethodChannel('com.privi.app/mediastore');

  Future<Uint8List?> frameAtTime({
    required String path,
    required Duration position,
    int maxSize = 220,
    bool exact = false,
    int rotationQuarterTurns = 0,
    int quality = 78,
  }) {
    return _channel.invokeMethod<Uint8List>('videoFrameAtTime', {
      'path': path,
      'timeUs': position.inMicroseconds,
      'maxSize': maxSize,
      'exact': exact,
      'rotationQuarterTurns': rotationQuarterTurns,
      'quality': quality,
    });
  }

  Future<Uint8List?> rotateImageBytes({
    required Uint8List bytes,
    required int rotationQuarterTurns,
    int quality = 92,
  }) {
    return _channel.invokeMethod<Uint8List>('rotateImageBytes', {
      'bytes': bytes,
      'rotationQuarterTurns': rotationQuarterTurns,
      'quality': quality,
    });
  }
}
