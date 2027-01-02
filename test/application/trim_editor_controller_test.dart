import 'package:flutter_test/flutter_test.dart';
import 'package:privi/application/media/trim_editor_controller.dart';
import 'package:privi/domain/models/trim_edit.dart';

import '../support/fake_video_trimmer.dart';

Duration _s(num seconds) => Duration(milliseconds: (seconds * 1000).round());
TrimRange _r(num start, num end) => TrimRange(_s(start), _s(end));

void main() {
  late TrimEditorController editor;

  setUp(() {
    editor = TrimEditorController(
      trimmer: FakeVideoTrimmer(),
      path: '/video.mp4',
      duration: _s(60),
    );
  });

  tearDown(() => editor.dispose());

  test('a start lands on a keyframe while an end stays exact', () async {
    expect(await editor.setStart(_s(12)), isTrue);
    expect(await editor.setEnd(_s(33.3)), isTrue);
    expect(editor.edit.segments, [_r(10, 33.3)]);
  });

  test('switching to remove mode snaps the points that become starts',
      () async {
    await editor.setStart(_s(12));
    await editor.setEnd(_s(33.3));
    expect(await editor.toggleMode(), isTrue);
    expect(editor.edit.keptRanges, [_r(0, 10), _r(30, 60)]);
  });

  test('undo and redo restore whole edits, and a new edit clears redo',
      () async {
    await editor.split(_s(21));
    await editor.removeSelected();
    expect(editor.edit.segments, [_r(0, 20)]);
    editor.undo();
    expect(editor.edit.segments, [_r(0, 20), _r(20, 60)]);
    editor.undo();
    expect(editor.edit.hasChanges, isFalse);
    expect(editor.canUndo, isFalse);
    editor.redo();
    expect(editor.edit.segments, hasLength(2));
    await editor.setEnd(_s(50));
    expect(editor.canRedo, isFalse);
  });

  test('a refused operation changes neither the edit nor the history',
      () async {
    await editor.setEnd(_s(5));
    expect(await editor.split(_s(2)), isFalse, reason: 'no keyframe inside');
    expect(editor.edit.segments, [_r(0, 5)]);
    editor.undo();
    expect(editor.canUndo, isFalse);
  });

  test('quick taps apply in order', () async {
    final results = await Future.wait([
      editor.split(_s(20)),
      editor.split(_s(40)),
      editor.removeSelected(),
    ]);
    expect(results, everyElement(isTrue));
    expect(editor.edit.segments, [_r(0, 20), _r(20, 40)]);
  });
}
