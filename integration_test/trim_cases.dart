import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:privi/application/media/video_trim_controller.dart';
import 'package:privi/application/platform/video_trimmer.dart';
import 'package:privi/application/providers.dart';
import 'package:privi/core/l10n.dart';
import 'package:privi/core/theme/app_theme.dart';
import 'package:privi/data/services/platform/android_video_trimmer.dart';
import 'package:privi/data/services/video_frame_service.dart';
import 'package:privi/domain/models/media_item.dart';
import 'package:privi/domain/models/trim_edit.dart';
import 'package:privi/presentation/trim/trim_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef TrimPlaybackCheck = Future<Duration> Function(
  WidgetTester tester,
  File file,
  String label, {
  required double aspect,
  required int audioTracks,
});

Duration _ms(int milliseconds) => Duration(milliseconds: milliseconds);

/// Runs the real extractor and muxer, then plays their files in LibVLC.
void registerTrimCases({
  required Map<String, File> files,
  required Map<String, dynamic> metrics,
  required TrimPlaybackCheck checkPlayback,
  required Future<void> Function(WidgetTester tester, String label)
      captureEditor,
  required List<Override> editorOverrides,
}) {
  const portrait = 180 / 320;

  group('lossless trim', () {
    late Directory output;
    late AndroidVideoTrimmer trimmer;

    setUp(() async {
      output = await Directory.systemTemp.createTemp('privi-trim-cases-');
      trimmer = AndroidVideoTrimmer();
    });

    tearDown(() async {
      await trimmer.closeSource();
      await output.delete(recursive: true);
    });

    TrimOutputRequest request(String name, List<TrimRange> ranges) =>
        TrimOutputRequest(
          path: '${output.path}/$name.trimming',
          ranges: ranges,
        );

    Future<List<TrimmedFile>> export(
      String source,
      List<TrimOutputRequest> outputs, {
      void Function(double)? onProgress,
    }) =>
        trimmer.export(
          path: files[source]!.path,
          outputs: outputs,
          cancellation: TrimCancellation(),
          onProgress: onProgress,
        );

    void near(Duration actual, Duration expected, {int within = 250}) => expect(
          (actual - expected).inMilliseconds.abs(),
          lessThanOrEqualTo(within),
          reason: '$actual should be close to $expected',
        );

    testWidgets('recognizes what can be copied and finds keyframes',
        (tester) async {
      final found = <String, String>{};
      for (final MapEntry(key: name, value: file) in files.entries) {
        if (name.endsWith('.ass')) continue;
        found[name] = (await trimmer.inspect(file.path)).status.name;
      }
      metrics['trim_support'] = found;
      for (final name in [
        'portrait.mp4',
        'portrait-long.mp4',
        'landscape.mp4',
        'rotated.mp4',
        'rotated270.mp4',
        'sar.mp4',
        'sound-priming.mp4',
        'screen.mp4',
        'open-gop.mp4',
        'portrait.webm',
        'keyframes.webm',
      ]) {
        expect(found[name], 'supported', reason: name);
      }
      // Android leaves Dolby sound in MKV out of its track list altogether.
      for (final name in ['tracks.mkv', 'hevc.mkv']) {
        expect((await trimmer.inspect(files[name]!.path)).audioTracks, 0);
      }
      // Its first picture needs a keyframe that an edit list hides.
      expect(found['hidden-start.mp4'], 'unsupportedVideo');
      // AV1 in MP4 needs Android 14; this emulator runs Android 13.
      expect(found['av1.mkv'], 'unsupportedVideo');
      expect(found['corrupt.mp4'], 'unreadable');

      final path = files['portrait-long.mp4']!.path;
      final keyframes = (await trimmer.keyframesIn(
        path,
        TrimRange(Duration.zero, _ms(60000)),
        limit: 50,
      ))!;
      metrics['trim_keyframes_ms'] =
          keyframes.map((time) => time.inMilliseconds).toList();
      // Every 250 frames at 24 fps, as ffprobe reports for this fixture.
      expect(keyframes, hasLength(6));
      for (final (index, time) in keyframes.indexed) {
        near(time, Duration(microseconds: index * 250000000 ~/ 24), within: 1);
      }
      expect(
        await trimmer.keyframesIn(
          path,
          TrimRange(Duration.zero, _ms(60000)),
          limit: 3,
        ),
        isNull,
      );
      final on = await trimmer.keyframesAround(path, keyframes[2]);
      expect(on.at, keyframes[2]);
      expect(on.previous, keyframes[1]);
      expect(on.next, keyframes[3]);
    });

    testWidgets('one range starts on its keyframe and keeps picture and sound',
        (tester) async {
      const name = 'portrait-long.mp4';
      final path = files[name]!.path;
      final start = (await trimmer.keyframesAround(path, _ms(12000))).previous!;
      final progress = <double>[];
      final clip = (await export(
        name,
        [
          request('single', [TrimRange(start, _ms(25000))]),
        ],
        onProgress: progress.add,
      ))
          .single;
      near(clip.duration, _ms(25000) - start);
      expect(progress.last, 1);
      expect(File(clip.path).lengthSync(), clip.sizeBytes);

      // The same sample decodes to the same picture in both files.
      final frames = VideoFrameService();
      expect(
        await frames.frameAtTime(path: clip.path, position: Duration.zero),
        await frames.frameAtTime(path: path, position: start),
      );
      near(
        await checkPlayback(
          tester,
          File(clip.path),
          'single',
          aspect: portrait,
          audioTracks: 1,
        ),
        clip.duration,
      );
    });

    testWidgets('joined ranges stay in step, and parts can be separate files',
        (tester) async {
      const name = 'portrait-long.mp4';
      final path = files[name]!.path;
      final keyframes = (await trimmer.keyframesIn(
        path,
        TrimRange(Duration.zero, _ms(60000)),
        limit: 50,
      ))!;
      final first = TrimRange(keyframes[1], _ms(14000));
      final second = TrimRange(keyframes[3], _ms(60000));
      final merged = (await export(name, [
        request('merged', [first, second]),
      ]))
          .single;
      near(merged.duration, first.length + second.length, within: 400);

      // The join must show the second range's first frame.
      final joins = (await trimmer.keyframesIn(
        merged.path,
        TrimRange(Duration.zero, merged.duration),
        limit: 50,
      ))!;
      near(joins[1], first.length);
      final frames = VideoFrameService();
      expect(
        await frames.frameAtTime(path: merged.path, position: joins[1]),
        await frames.frameAtTime(path: path, position: keyframes[3]),
      );
      await checkPlayback(
        tester,
        File(merged.path),
        'merged',
        aspect: portrait,
        audioTracks: 1,
      );

      final separate = await export(name, [
        request('part-1', [first]),
        request('part-2', [second]),
      ]);
      near(separate[0].duration, first.length);
      near(separate[1].duration, second.length);
    });

    testWidgets('keeps rotation, every audio track, and WebM', (tester) async {
      for (final name in [
        'rotated.mp4',
        'rotated270.mp4',
        'portrait.mp4',
        'portrait.webm',
      ]) {
        final source = await trimmer.inspect(files[name]!.path);
        expect(source.extension, name.endsWith('webm') ? '.webm' : '.mp4');
        final clip = (await export(name, [
          request(name, [TrimRange(Duration.zero, _ms(1500))]),
        ]))
            .single;
        final result = await trimmer.inspect(clip.path);
        expect(result.audioTracks, source.audioTracks, reason: name);
        expect(result.extension, source.extension);
        near(clip.duration, _ms(1500));
        await checkPlayback(
          tester,
          File(clip.path),
          name,
          aspect: portrait,
          audioTracks: source.audioTracks,
        );
      }
      expect(
        (await trimmer.inspect(files['portrait.mp4']!.path)).audioTracks,
        2,
      );
    });

    testWidgets('keeps sound whose first packets are hidden', (tester) async {
      final clip = (await export('sound-priming.mp4', [
        request('priming', [TrimRange(Duration.zero, _ms(3000))]),
      ]))
          .single;
      expect((await trimmer.inspect(clip.path)).audioTracks, 1);
      near(clip.duration, _ms(3000));
      await checkPlayback(
        tester,
        File(clip.path),
        'sound-priming',
        aspect: portrait,
        audioTracks: 1,
      );
    });

    testWidgets('finds WebM keyframes although Opus shifts every seek',
        (tester) async {
      final path = files['keyframes.webm']!.path;
      expect(
        await trimmer.keyframesIn(
          path,
          TrimRange(Duration.zero, _ms(3000)),
          limit: 50,
        ),
        [Duration.zero, _ms(1000), _ms(2000)],
      );
      final around = await trimmer.keyframesAround(path, _ms(1000));
      expect(
        (around.at, around.previous, around.next),
        (_ms(1000), Duration.zero, _ms(2000)),
      );
      final clip = (await export('keyframes.webm', [
        request('webm', [TrimRange(_ms(1000), _ms(3000))]),
      ]))
          .single;
      near(clip.duration, _ms(2000));
      // The platform's own frame lookup has the same 80 ms offset, so aim the
      // reference past it.
      final frames = VideoFrameService();
      final first =
          await frames.frameAtTime(path: clip.path, position: Duration.zero);
      expect(
        first,
        await frames.frameAtTime(path: path, position: _ms(1100)),
      );
      expect(
        first,
        isNot(await frames.frameAtTime(path: path, position: Duration.zero)),
      );
    });

    testWidgets('ends a clip where the range ends', (tester) async {
      // One picture after 3 still seconds: its length must not become 3 s.
      final still = (await export('screen.mp4', [
        request('still', [TrimRange(Duration.zero, _ms(7010))]),
      ]))
          .single;
      near(still.duration, _ms(7010), within: 100);

      // The last pictures before a keyframe are stored after it.
      const name = 'open-gop.mp4';
      final keyframes = (await trimmer.keyframesIn(
        files[name]!.path,
        TrimRange(Duration.zero, _ms(4000)),
        limit: 50,
      ))!;
      expect(keyframes, hasLength(4));
      final part = TrimRange(keyframes[1], keyframes[2]);
      final clip = (await export(name, [
        request('open-gop', [part]),
      ]))
          .single;
      expect(clip.duration, greaterThanOrEqualTo(part.length));
      near(clip.duration, part.length, within: 60);
    });

    testWidgets('keeps the shape of non-square pixels', (tester) async {
      final info = await trimmer.inspect(files['sar.mp4']!.path);
      expect(info.aspectRatio, closeTo(640 / 180, 0.02));
      final clip = (await export('sar.mp4', [
        request('sar', [TrimRange(Duration.zero, _ms(2000))]),
      ]))
          .single;
      await checkPlayback(
        tester,
        File(clip.path),
        'sar',
        aspect: 640 / 180,
        audioTracks: 0,
      );
    });

    testWidgets('cancelling or failing leaves no file', (tester) async {
      final cancellation = TrimCancellation()..cancel();
      await expectLater(
        trimmer.export(
          path: files['portrait-long.mp4']!.path,
          outputs: [
            request('cancelled', [TrimRange(Duration.zero, _ms(60000))]),
          ],
          cancellation: cancellation,
        ),
        throwsA(
          isA<TrimException>().having(
            (error) => error.failure,
            'failure',
            TrimFailure.cancelled,
          ),
        ),
      );
      await expectLater(
        export('corrupt.mp4', [
          request('corrupt', [TrimRange(Duration.zero, _ms(1000))]),
        ]),
        throwsA(isA<TrimException>()),
      );
      expect(output.listSync(), isEmpty);
    });

    Future<void> wait(WidgetTester tester, int milliseconds) async {
      final watch = Stopwatch()..start();
      while (watch.elapsedMilliseconds < milliseconds) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> withEditor(
      WidgetTester tester,
      String name,
      Duration position,
      Future<void> Function() body,
    ) async {
      SharedPreferences.setMockInitialValues({'locale_code': 'en'});
      final preferences = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          videoTrimmerProvider.overrideWithValue(trimmer),
          ...editorOverrides,
        ],
      );
      final file = files[name]!;
      try {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.dark,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: TrimPage(
                source: VaultTrimSource(
                  MediaItem(
                    id: 'synthetic-trim-video',
                    privatePath: file.path,
                    originalName: name,
                    mimeType: 'video/mp4',
                    isVideo: true,
                    rating: 0,
                    dateAdded: DateTime(2026),
                    sizeBytes: file.lengthSync(),
                  ),
                ),
                initialPosition: position,
              ),
            ),
          ),
        );
        await wait(tester, 5000);
        await body();
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 500));
        container.dispose();
      }
    }

    testWidgets('the editor shows a paused picture and follows keyframes',
        (tester) async {
      await withEditor(tester, 'portrait-long.mp4', _ms(12000), () async {
        expect(find.textContaining('00:12.0'), findsOneWidget);
        await captureEditor(tester, 'trim-editor-opened');

        await tester.tap(find.text('Set start'));
        await wait(tester, 1200);
        expect(find.textContaining('00:10.41 – '), findsOneWidget);
        await tester.tap(find.byTooltip('Next keyframe'));
        await wait(tester, 1200);
        await tester.tap(find.text('Split'));
        await wait(tester, 1200);
        expect(find.textContaining('00:20.83 – '), findsOneWidget);
        await captureEditor(tester, 'trim-editor-split');
      });
    });

    testWidgets('the editor refuses sound that Android cannot copy',
        (tester) async {
      await withEditor(tester, 'tracks.mkv', Duration.zero, () async {
        expect(
          find.text(
            "This video's audio format can't be trimmed without re-encoding.",
          ),
          findsOneWidget,
        );
        expect(find.text('Export'), findsNothing);
      });
    });
  });
}
