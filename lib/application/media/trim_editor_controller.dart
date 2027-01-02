import 'package:flutter/foundation.dart';

import '../../domain/models/trim_edit.dart';
import '../platform/video_trimmer.dart';

/// Editing history over [TrimEdit], with every cut-in held on a keyframe.
///
/// What [edit] shows is what an export writes: an operation is published only
/// after its cut-in points were checked against the real file.
class TrimEditorController extends ChangeNotifier {
  TrimEditorController({
    required VideoTrimmer trimmer,
    required this.path,
    required Duration duration,
  })  : _trimmer = trimmer,
        _edit = TrimEdit.initial(duration);

  final VideoTrimmer _trimmer;
  final String path;

  TrimEdit _edit;
  final _undo = <TrimEdit>[];
  final _redo = <TrimEdit>[];
  final _knownKeyframes = <Duration>{};
  Future<void> _operations = Future<void>.value();
  bool _disposed = false;

  TrimEdit get edit => _edit;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Each operation returns false when it does not fit at that position.
  Future<bool> setStart(Duration position) =>
      _apply((edit) => edit.setStart(position));

  Future<bool> setEnd(Duration position) =>
      _apply((edit) => edit.setEnd(position));

  Future<bool> add(Duration position) => _apply((edit) => edit.add(position));

  Future<bool> split(Duration position) =>
      _apply((edit) => edit.splitAt(position));

  Future<bool> removeSelected() => _apply((edit) => edit.removeSelected());

  Future<bool> toggleMode() => _apply(
        (edit) => edit.withMode(
          edit.mode == TrimMode.keep ? TrimMode.remove : TrimMode.keep,
        ),
      );

  /// Selection is not an edit, so it never enters the undo history.
  void select(int index) {
    if (index < 0 || index >= _edit.segments.length) return;
    _edit = _edit.select(index);
    notifyListeners();
  }

  void undo() => _travel(_undo, _redo);

  void redo() => _travel(_redo, _undo);

  Future<KeyframesAround> keyframesAround(Duration position) =>
      _trimmer.keyframesAround(path, position);

  void _travel(List<TrimEdit> from, List<TrimEdit> to) {
    if (from.isEmpty) return;
    to.add(_edit);
    _edit = from.removeLast();
    notifyListeners();
  }

  /// Serialized, so a quick second tap builds on the first tap's result.
  Future<bool> _apply(TrimEdit? Function(TrimEdit edit) change) {
    final result = _operations.then((_) async {
      if (_disposed) return false;
      final base = _edit;
      final changed = change(base);
      if (changed == null) return false;
      final next = await _snap(changed);
      // An undo during the keyframe lookup wins over the pending change.
      if (_disposed || next == null || !identical(base, _edit)) return false;
      if (next == base) return true;
      _undo.add(base);
      _redo.clear();
      _edit = next;
      notifyListeners();
      return true;
    });
    _operations = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<TrimEdit?> _snap(TrimEdit changed) async {
    var edit = changed;
    while (true) {
      final point = edit.cutInPoints
          .where((point) => !_knownKeyframes.contains(point))
          .firstOrNull;
      if (point == null) return edit;
      final around = await keyframesAround(point);
      for (final keyframe in [around.at, around.previous, around.next]) {
        if (keyframe != null) _knownKeyframes.add(keyframe);
      }
      final snapped = edit.snapCutIn(point, around);
      if (snapped == null) return null;
      edit = snapped;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
