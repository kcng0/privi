/// `1:02:03.45`, or `02:03.45` under an hour.
String formatTrimTime(Duration time) {
  String two(int value) => value.toString().padLeft(2, '0');
  final hours = time.inHours;
  final text = '${two(time.inMinutes.remainder(60))}:'
      '${two(time.inSeconds.remainder(60))}.'
      '${two(time.inMilliseconds.remainder(1000) ~/ 10)}';
  return hours > 0 ? '$hours:$text' : text;
}

/// Decimal units, as the phone's own storage screens use.
String formatTrimSize(int bytes) {
  const units = ['kB', 'MB', 'GB'];
  var value = bytes / 1000;
  var unit = 0;
  while (value >= 1000 && unit < units.length - 1) {
    value /= 1000;
    unit++;
  }
  return '${value.toStringAsFixed(value < 10 ? 1 : 0)} ${units[unit]}';
}
