import 'package:flutter_test/flutter_test.dart';
import 'package:privi/domain/models/trim_edit.dart';

Duration _s(num seconds) => Duration(milliseconds: (seconds * 1000).round());
TrimRange _r(num start, num end) => TrimRange(_s(start), _s(end));

void main() {
  final whole = TrimEdit.initial(_s(60));

  test('marking start and end trims the initial whole-video segment', () {
    expect(whole.hasChanges, isFalse);
    final edit = whole.setStart(_s(10))!.setEnd(_s(20))!;
    expect(edit.keptRanges, [_r(10, 20)]);
    expect(edit.keptLength, _s(10));
    expect(edit.hasChanges, isTrue);
  });

  test('a start past the old end opens a new span instead of failing', () {
    final edit = whole.setEnd(_s(10))!.setStart(_s(30))!;
    expect(edit.segments, [_r(30, 60)]);
  });

  test('segments stay ordered and never overlap', () {
    final first = whole.setEnd(_s(10))!;
    final two = first.add(_s(30))!;
    expect(two.segments, [_r(0, 10), _r(30, 60)]);
    expect(two.selected, 1);
    final three = two.add(_s(20))!;
    expect(three.segments, [_r(0, 10), _r(20, 30), _r(30, 60)]);
    expect(three.add(_s(25)), isNull, reason: 'inside a segment');
    expect(two.setStart(_s(5)), isNull, reason: 'over the first segment');
    expect(first.setEnd(Duration.zero), isNull, reason: 'empty');
  });

  test('a split keeps the whole video and is joined for one output', () {
    final edit = whole.splitAt(_s(20))!;
    expect(edit.keptRanges, [_r(0, 20), _r(20, 60)]);
    expect(edit.mergedRanges, [_r(0, 60)]);
    expect(edit.splitAt(_s(20)), isNull);
  });

  test('remove mode exports everything between the segments', () {
    final edit = whole
        .setStart(_s(10))!
        .setEnd(_s(20))!
        .add(_s(40))!
        .setEnd(_s(50))!
        .withMode(TrimMode.remove);
    expect(edit.keptRanges, [_r(0, 10), _r(20, 40), _r(50, 60)]);
    expect(edit.cutInPoints, [_s(20), _s(50)]);
    expect(whole.withMode(TrimMode.remove).hasChanges, isFalse);
  });

  test('deleting the last segment leaves nothing to keep', () {
    final edit = whole.removeSelected()!;
    expect(edit.selected, isNull);
    expect(edit.hasChanges, isFalse);
    expect(edit.setStart(_s(1)), isNull);
    expect(edit.add(_s(5))!.segments, [_r(5, 60)]);
  });

  test('snapping picks the nearest keyframe and moves both split sides', () {
    final edit = whole.splitAt(_s(17))!.snapCutIn(
          _s(17),
          KeyframesAround(previous: _s(10), next: _s(20)),
        )!;
    expect(edit.segments, [_r(0, 20), _r(20, 60)]);
  });

  test('snapping falls back to the other keyframe, or refuses', () {
    final edit = whole.setStart(_s(18))!.setEnd(_s(19.5))!;
    final around = KeyframesAround(previous: _s(10), next: _s(20));
    expect(edit.snapCutIn(_s(18), around)!.segments, [_r(10, 19.5)]);
    expect(edit.snapCutIn(_s(18), KeyframesAround(next: _s(20))), isNull);
  });

  test('in remove mode the end of a removal snaps', () {
    final edit = whole
        .setStart(_s(13))!
        .setEnd(_s(28))!
        .withMode(TrimMode.remove)
        .snapCutIn(_s(28), KeyframesAround(previous: _s(20), next: _s(30)))!;
    expect(edit.segments, [_r(13, 30)]);
  });
}
