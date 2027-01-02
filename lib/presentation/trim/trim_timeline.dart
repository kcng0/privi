import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../domain/models/trim_edit.dart';
import 'trim_format.dart';

typedef TrimFrameLoader = Future<Uint8List?> Function(Duration position);
typedef TrimKeyframeLoader = Future<List<Duration>?> Function(
  TrimRange window, {
  required int limit,
});

/// Zoomable filmstrip with the playhead, segments, and keyframes.
///
/// One finger moves the playhead or an edge of the selected segment. Two
/// fingers zoom and pan.
class TrimTimeline extends StatefulWidget {
  const TrimTimeline({
    super.key,
    required this.edit,
    required this.position,
    required this.loadFrame,
    required this.loadKeyframes,
    required this.onScrub,
    required this.onSelect,
    required this.onEdge,
  });

  final TrimEdit edit;
  final ValueListenable<Duration> position;
  final TrimFrameLoader loadFrame;
  final TrimKeyframeLoader loadKeyframes;
  final ValueChanged<Duration> onScrub;
  final ValueChanged<int> onSelect;

  /// A dragged edge of the selected segment, committed when released.
  final void Function(Duration position, {required bool start}) onEdge;

  static const height = 92.0;

  @override
  State<TrimTimeline> createState() => _TrimTimelineState();
}

enum _Drag { scrub, startEdge, endEdge, zoom }

class _TrimTimelineState extends State<TrimTimeline> {
  static const _rulerHeight = 18.0;
  static const _handleReach = 28.0;
  static const _tileWidth = 52.0;
  static const _maxTiles = 96;
  static const _smallestWindow = Duration(seconds: 2);

  double _width = 0;
  double _zoom = 1;

  /// Left edge of the view, in microseconds.
  double _originUs = 0;

  _Drag? _drag;
  Duration? _edge;

  /// A scale gesture only starts after the finger moved, which can be past
  /// the edge it meant to grab.
  Offset _touchDown = Offset.zero;
  double _zoomAtStart = 1;
  double _anchorUs = 0;

  final _tiles = <(int, int), ui.Image?>{};
  bool _loadingTiles = false;
  List<Duration> _keyframes = const [];
  Timer? _keyframeTimer;
  int _keyframeRequest = 0;

  double get _durationUs =>
      math.max(1, widget.edit.duration.inMicroseconds).toDouble();
  double get _windowUs => _durationUs / _zoom;
  double get _maxZoom =>
      math.max(1, _durationUs / _smallestWindow.inMicroseconds);

  @override
  void initState() {
    super.initState();
    widget.position.addListener(_followPlayhead);
  }

  @override
  void didUpdateWidget(TrimTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.position, widget.position)) {
      oldWidget.position.removeListener(_followPlayhead);
      widget.position.addListener(_followPlayhead);
    }
  }

  @override
  void dispose() {
    widget.position.removeListener(_followPlayhead);
    _keyframeTimer?.cancel();
    for (final image in _tiles.values) {
      image?.dispose();
    }
    super.dispose();
  }

  Duration _timeAt(double x) => Duration(
        microseconds:
            (_originUs + x / _width * _windowUs).clamp(0, _durationUs).round(),
      );

  double _xOf(Duration time) =>
      (time.inMicroseconds - _originUs) / _windowUs * _width;

  /// Turns the page when the playhead leaves a zoomed view.
  void _followPlayhead() {
    if (_drag != null || _zoom <= 1 || _width <= 0) return;
    final position = widget.position.value.inMicroseconds.toDouble();
    if (position >= _originUs && position <= _originUs + _windowUs) return;
    setState(() => _moveOrigin(position - _windowUs * 0.1));
  }

  void _moveOrigin(double originUs) {
    _originUs = originUs.clamp(0, _durationUs - _windowUs);
    _scheduleKeyframes();
  }

  void _start(ScaleStartDetails details) {
    final x = details.localFocalPoint.dx;
    if (details.pointerCount > 1) return _startZoom(x);
    final selected = widget.edit.selectedSegment;
    // The ruler always moves the playhead, also where an edge is below it.
    if (selected != null && _touchDown.dy > _rulerHeight) {
      final toStart = (_touchDown.dx - _xOf(selected.start)).abs();
      final toEnd = (_touchDown.dx - _xOf(selected.end)).abs();
      if (math.min(toStart, toEnd) <= _handleReach) {
        _drag = toStart < toEnd ? _Drag.startEdge : _Drag.endEdge;
        return;
      }
    }
    _drag = _Drag.scrub;
    widget.onScrub(_timeAt(x));
  }

  void _startZoom(double x) {
    _drag = _Drag.zoom;
    _edge = null;
    _zoomAtStart = _zoom;
    _anchorUs = _originUs + x / _width * _windowUs;
  }

  void _update(ScaleUpdateDetails details) {
    final x = details.localFocalPoint.dx;
    if (details.pointerCount > 1 && _drag != _Drag.zoom) _startZoom(x);
    switch (_drag) {
      case _Drag.scrub:
        widget.onScrub(_timeAt(x));
      case _Drag.startEdge || _Drag.endEdge:
        final edge =
            widget.edit.clampEdge(_timeAt(x), start: _drag == _Drag.startEdge);
        setState(() => _edge = edge);
        widget.onScrub(edge);
      case _Drag.zoom:
        if (details.pointerCount < 2) return;
        setState(() {
          _zoom = (_zoomAtStart * details.scale).clamp(1, _maxZoom);
          _moveOrigin(_anchorUs - x / _width * _windowUs);
        });
      case null:
        break;
    }
  }

  void _end(ScaleEndDetails details) {
    // Lifting one of two fingers ends one gesture and starts another.
    if (details.pointerCount > 0) return;
    final edge = _edge;
    final drag = _drag;
    setState(() {
      _edge = null;
      _drag = null;
    });
    if (edge != null) widget.onEdge(edge, start: drag == _Drag.startEdge);
  }

  void _tap(TapUpDetails details) {
    final time = _timeAt(details.localPosition.dx);
    final segment = widget.edit.segmentAt(time);
    if (segment != null) widget.onSelect(segment);
    widget.onScrub(time);
  }

  void _resize(double width) {
    if (width == _width) return;
    _width = width;
    _scheduleKeyframes();
  }

  void _scheduleKeyframes() {
    _keyframeTimer?.cancel();
    _keyframeTimer = Timer(const Duration(milliseconds: 180), () {
      unawaited(_loadKeyframes());
    });
  }

  Future<void> _loadKeyframes() async {
    final request = ++_keyframeRequest;
    final window = TrimRange(
      Duration(microseconds: _originUs.round()),
      Duration(microseconds: (_originUs + _windowUs).round()),
    );
    List<Duration>? found;
    try {
      // Denser ticks would only be a solid bar, so stop asking there.
      found = await widget.loadKeyframes(window, limit: _width ~/ 7);
    } catch (error) {
      debugPrint('trim keyframes: $error');
    }
    if (!mounted || request != _keyframeRequest) return;
    setState(() => _keyframes = found ?? const []);
  }

  /// Zoom levels double, so panning and small pinches reuse tiles.
  int get _level => (math.log(_zoom) / math.ln2).floor();

  double _tileUs(int level) =>
      _durationUs / math.max(1, _width / _tileWidth) / math.pow(2, level);

  Iterable<(int, int)> get _visibleTiles sync* {
    if (_width <= 0) return;
    final level = _level;
    final tileUs = _tileUs(level);
    final last = ((_originUs + _windowUs) / tileUs).ceil();
    for (var index = _originUs ~/ tileUs; index < last; index++) {
      if (index * tileUs < _durationUs) yield (level, index);
    }
  }

  /// One extraction at a time, always for what is on screen now.
  Future<void> _loadTiles() async {
    if (_loadingTiles) return;
    _loadingTiles = true;
    try {
      while (mounted) {
        final tile = _visibleTiles
            .where((tile) => !_tiles.containsKey(tile))
            .firstOrNull;
        if (tile == null) return;
        final image = await _decode(tile);
        if (!mounted) {
          image?.dispose();
          return;
        }
        setState(() {
          _tiles[tile] = image;
          while (_tiles.length > _maxTiles) {
            _tiles.remove(_tiles.keys.first)?.dispose();
          }
        });
      }
    } finally {
      _loadingTiles = false;
    }
  }

  Future<ui.Image?> _decode((int, int) tile) async {
    final (level, index) = tile;
    try {
      final bytes = await widget.loadFrame(
        Duration(microseconds: ((index + 0.5) * _tileUs(level)).round()),
      );
      if (bytes == null || bytes.isEmpty) return null;
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } catch (error) {
      // A missing picture must not stop the edit.
      debugPrint('trim filmstrip: $error');
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: TrimTimeline.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          _resize(constraints.maxWidth);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_loadTiles());
          });
          return Semantics(
            slider: true,
            value: formatTrimTime(widget.position.value),
            child: Listener(
              onPointerDown: (event) => _touchDown = event.localPosition,
              child: GestureDetector(
                key: const Key('trim-timeline'),
                behavior: HitTestBehavior.opaque,
                onTapUp: _tap,
                onScaleStart: _start,
                onScaleUpdate: _update,
                onScaleEnd: _end,
                child: ClipRect(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _TimelinePainter(
                      state: this,
                      edit: widget.edit,
                      position: widget.position,
                      scheme: scheme,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TimelinePainter extends CustomPainter {
  _TimelinePainter({
    required this.state,
    required this.edit,
    required this.position,
    required this.scheme,
  }) : super(repaint: position);

  final _TrimTimelineState state;
  final TrimEdit edit;
  final ValueListenable<Duration> position;
  final ColorScheme scheme;

  static const _ruler = _TrimTimelineState._rulerHeight;
  static const _stripHeight = 58.0;
  static const _strip = _ruler + _stripHeight;

  @override
  void paint(Canvas canvas, Size size) {
    _paintRuler(canvas, size);
    _paintFilm(canvas, size);
    _paintSegments(canvas, size);
    _paintKeyframes(canvas, size);
    _paintPlayhead(canvas, size);
  }

  void _paintRuler(Canvas canvas, Size size) {
    const steps = [0.1, 0.2, 0.5, 1, 2, 5, 10, 30, 60, 120, 300, 600, 1800];
    final windowSeconds = state._windowUs / 1e6;
    final labels = math.max(1, size.width / 84);
    final step = steps.firstWhere(
      (step) => windowSeconds / step <= labels,
      orElse: () => 3600,
    );
    final line = Paint()..color = Colors.white30;
    for (var index = (state._originUs / 1e6 / step).ceil();; index++) {
      final time = Duration(microseconds: (index * step * 1e6).round());
      final x = state._xOf(time);
      if (x > size.width || time > edit.duration) break;
      canvas.drawLine(Offset(x, _ruler - 5), Offset(x, _ruler), line);
      final label = TextPainter(
        text: TextSpan(
          text: formatTrimTime(time).replaceFirst(
            RegExp(step < 1 ? r'\d$' : r'\.\d+$'),
            '',
          ),
          style: const TextStyle(color: Colors.white54, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      if (x + 3 + label.width <= size.width) {
        label.paint(canvas, Offset(x + 3, 0));
      }
      label.dispose();
    }
  }

  void _paintFilm(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(0, _ruler, size.width, _stripHeight),
      Paint()..color = Colors.white10,
    );
    for (final tile in state._visibleTiles) {
      final (level, index) = tile;
      final tileUs = state._tileUs(level);
      final bounds = Rect.fromLTRB(
        (index * tileUs - state._originUs) / state._windowUs * size.width,
        _ruler,
        ((index + 1) * tileUs - state._originUs) / state._windowUs * size.width,
        _strip,
      );
      final image = state._tiles[tile] ??
          // Show a coarser picture until the sharper one is ready.
          state._tiles[(0, (index + 0.5) * tileUs ~/ state._tileUs(0))];
      if (image == null) continue;
      paintImage(
        canvas: canvas,
        rect: bounds,
        image: image,
        fit: BoxFit.cover,
      );
    }
  }

  void _paintSegments(Canvas canvas, Size size) {
    final removing = edit.mode == TrimMode.remove;
    final accent = removing ? scheme.error : scheme.primary;
    final shade = Paint()..color = Colors.black.withValues(alpha: 0.66);
    Rect area(Duration from, Duration to) =>
        Rect.fromLTRB(state._xOf(from), _ruler, state._xOf(to), _strip);

    var from = Duration.zero;
    for (final kept in edit.keptRanges) {
      canvas.drawRect(area(from, kept.start), shade);
      from = kept.end;
    }
    canvas.drawRect(area(from, edit.duration), shade);

    for (final (index, segment) in edit.segments.indexed) {
      final selected = index == edit.selected;
      var bounds = area(segment.start, segment.end);
      final edge = state._edge;
      if (selected && edge != null) {
        bounds = state._drag == _Drag.startEdge
            ? area(edge, segment.end)
            : area(segment.start, edge);
      }
      canvas.drawRect(
        bounds.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? 3 : 1.5
          ..color = selected ? accent : accent.withValues(alpha: 0.6),
      );
      if (!selected) continue;
      for (final x in [bounds.left, bounds.right]) {
        final handle = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(
              x.clamp(5, math.max(5, size.width - 5)),
              _ruler + _stripHeight / 2,
            ),
            width: 10,
            height: _stripHeight,
          ),
          const Radius.circular(3),
        );
        if (x < -6 || x > size.width + 6) continue;
        canvas.drawRRect(handle, Paint()..color = accent);
        canvas.drawLine(
          handle.center - const Offset(0, 9),
          handle.center + const Offset(0, 9),
          Paint()
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..color = removing ? scheme.onError : scheme.onPrimary,
        );
      }
    }
  }

  void _paintKeyframes(Canvas canvas, Size size) {
    final tick = Paint()
      ..strokeWidth = 1.5
      ..color = Colors.white60;
    for (final keyframe in state._keyframes) {
      final x = state._xOf(keyframe);
      if (x < 0 || x > size.width) continue;
      canvas.drawLine(Offset(x, _strip + 3), Offset(x, _strip + 10), tick);
    }
  }

  void _paintPlayhead(Canvas canvas, Size size) {
    final x = state._xOf(position.value);
    if (x < -2 || x > size.width + 2) return;
    final visible = x.clamp(1.0, math.max(1.0, size.width - 1)).toDouble();
    canvas.drawLine(
      Offset(visible, _ruler - 4),
      Offset(visible, _strip + 12),
      Paint()
        ..strokeWidth = 4
        ..color = Colors.black54,
    );
    canvas.drawLine(
      Offset(visible, _ruler - 4),
      Offset(visible, _strip + 12),
      Paint()
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_TimelinePainter oldDelegate) => true;
}
