import 'package:flutter/foundation.dart';

/// A half-open part of a video, in source time.
@immutable
class TrimRange {
  const TrimRange(this.start, this.end);

  final Duration start;
  final Duration end;

  Duration get length => end - start;

  bool contains(Duration position) => position >= start && position < end;

  @override
  bool operator ==(Object other) =>
      other is TrimRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'TrimRange($start, $end)';
}

/// Whether the marked segments are exported, or everything between them.
enum TrimMode { keep, remove }

/// The closest keyframes around a position. [at] is set when the position is
/// itself a keyframe.
@immutable
class KeyframesAround {
  const KeyframesAround({this.at, this.previous, this.next});

  final Duration? at;
  final Duration? previous;
  final Duration? next;
}

/// One immutable editing state.
///
/// Segments are ordered, never overlap, and always keep [minimumLength].
/// Operations that cannot hold those rules return null and change nothing.
@immutable
class TrimEdit {
  const TrimEdit._({
    required this.duration,
    required this.segments,
    required this.selected,
    required this.mode,
  });

  /// Starts with the whole video marked, so one start or end mark is a trim.
  factory TrimEdit.initial(Duration duration) => TrimEdit._(
        duration: duration,
        segments: List.unmodifiable([TrimRange(Duration.zero, duration)]),
        selected: 0,
        mode: TrimMode.keep,
      );

  static const minimumLength = Duration(milliseconds: 100);

  final Duration duration;
  final List<TrimRange> segments;

  /// Index into [segments], or null when there are none.
  final int? selected;
  final TrimMode mode;

  TrimRange? get selectedSegment =>
      selected == null ? null : segments[selected!];

  int? segmentAt(Duration position) {
    final index = segments.indexWhere((range) => range.contains(position));
    return index < 0 ? null : index;
  }

  TrimEdit select(int index) => _copy(segments, index);

  TrimEdit? setStart(Duration position) {
    final index = selected;
    if (index == null) return null;
    final window = _window(index);
    final segment = segments[index];
    // Marking a start past the old end begins a new span, as on a desktop
    // timeline, instead of refusing the mark.
    final end =
        position + minimumLength <= segment.end ? segment.end : window.end;
    return _resize(index, TrimRange(position, end));
  }

  TrimEdit? setEnd(Duration position) {
    final index = selected;
    if (index == null) return null;
    return _resize(index, TrimRange(segments[index].start, position));
  }

  /// Adds a segment from [position] to the next segment or the video's end.
  TrimEdit? add(Duration position) {
    if (segmentAt(position) != null) return null;
    final index = segments.where((range) => range.end <= position).length;
    final end = index < segments.length ? segments[index].start : duration;
    final added = TrimRange(position, end);
    if (added.length < minimumLength) return null;
    return _copy([...segments]..insert(index, added), index);
  }

  TrimEdit? splitAt(Duration position) {
    final index = segmentAt(position);
    if (index == null) return null;
    final segment = segments[index];
    final parts = [
      TrimRange(segment.start, position),
      TrimRange(position, segment.end),
    ];
    if (parts.any((part) => part.length < minimumLength)) return null;
    return _copy(
      [...segments]..replaceRange(index, index + 1, parts),
      index + 1,
    );
  }

  TrimEdit? removeSelected() {
    final index = selected;
    if (index == null) return null;
    final next = [...segments]..removeAt(index);
    return _copy(
      next,
      next.isEmpty ? null : index.clamp(0, next.length - 1),
    );
  }

  TrimEdit withMode(TrimMode mode) => TrimEdit._(
        duration: duration,
        segments: segments,
        selected: selected,
        mode: mode,
      );

  /// What ends up in the exported video, in order. Parts that touch stay
  /// separate so a split can still be exported as separate files.
  List<TrimRange> get keptRanges {
    if (mode == TrimMode.keep) return segments;
    final kept = <TrimRange>[];
    var from = Duration.zero;
    for (final segment in segments) {
      if (segment.start > from) kept.add(TrimRange(from, segment.start));
      from = segment.end;
    }
    if (from < duration) kept.add(TrimRange(from, duration));
    return List.unmodifiable(kept);
  }

  /// [keptRanges] with touching parts joined, for a single output file.
  List<TrimRange> get mergedRanges {
    final merged = <TrimRange>[];
    for (final range in keptRanges) {
      if (merged.isNotEmpty && merged.last.end == range.start) {
        merged.last = TrimRange(merged.last.start, range.end);
      } else {
        merged.add(range);
      }
    }
    return List.unmodifiable(merged);
  }

  Duration get keptLength =>
      keptRanges.fold(Duration.zero, (sum, range) => sum + range.length);

  /// False when an export would only reproduce the source.
  bool get hasChanges =>
      keptRanges.isNotEmpty &&
      !(keptRanges.length == 1 &&
          keptRanges.single == TrimRange(Duration.zero, duration));

  /// Positions where copied video begins. Each must be a keyframe, because
  /// samples are copied without re-encoding.
  List<Duration> get cutInPoints => [
        for (final range in keptRanges)
          if (range.start > Duration.zero) range.start,
      ];

  /// Moves one cut-in [point] to the nearest keyframe that keeps the segments
  /// valid. Both sides of a split move together. Null when none fits.
  TrimEdit? snapCutIn(Duration point, KeyframesAround keyframes) {
    if (keyframes.at == point) return this;
    final candidates = [
      if (keyframes.previous case final previous?) previous,
      if (keyframes.next case final next?) next,
    ]..sort((a, b) => (a - point).abs().compareTo((b - point).abs()));
    for (final keyframe in candidates) {
      final moved = [
        for (final segment in segments)
          TrimRange(
            segment.start == point ? keyframe : segment.start,
            segment.end == point ? keyframe : segment.end,
          ),
      ];
      if (_valid(moved)) return _copy(moved, selected);
    }
    return null;
  }

  /// Limits a dragged edge of the selected segment to where it can go.
  Duration clampEdge(Duration position, {required bool start}) {
    final index = selected!;
    final window = _window(index);
    final segment = segments[index];
    final low = start ? window.start : segment.start + minimumLength;
    final high = start ? segment.end - minimumLength : window.end;
    return position < low ? low : (position > high ? high : position);
  }

  TrimRange _window(int index) => TrimRange(
        index == 0 ? Duration.zero : segments[index - 1].end,
        index == segments.length - 1 ? duration : segments[index + 1].start,
      );

  TrimEdit? _resize(int index, TrimRange range) {
    final next = [...segments]..[index] = range;
    return _valid(next) ? _copy(next, index) : null;
  }

  bool _valid(List<TrimRange> ranges) {
    var from = Duration.zero;
    for (final range in ranges) {
      if (range.start < from || range.length < minimumLength) return false;
      from = range.end;
    }
    return from <= duration;
  }

  TrimEdit _copy(List<TrimRange> segments, int? selected) => TrimEdit._(
        duration: duration,
        segments: List.unmodifiable(segments),
        selected: selected,
        mode: mode,
      );

  @override
  bool operator ==(Object other) =>
      other is TrimEdit &&
      other.duration == duration &&
      other.selected == selected &&
      other.mode == mode &&
      listEquals(other.segments, segments);

  @override
  int get hashCode =>
      Object.hash(duration, selected, mode, Object.hashAll(segments));
}
