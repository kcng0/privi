import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privi/application/lock/lock_controller.dart';
import 'package:privi/application/media/video_trim_controller.dart';
import 'package:privi/application/platform/video_trimmer.dart';
import 'package:privi/application/player/player_controller.dart';
import 'package:privi/application/providers.dart';
import 'package:privi/core/theme/app_theme.dart';
import 'package:privi/domain/enums.dart';
import 'package:privi/domain/models/media_item.dart';
import 'package:privi/domain/models/trim_edit.dart';
import 'package:privi/l10n/app_localizations.dart';
import 'package:privi/presentation/player/player_screen.dart';
import 'package:privi/presentation/trim/trim_page.dart';
import 'package:privi/presentation/viewer/viewer_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../support/fake_video_trimmer.dart';

class _Lock extends LockController {
  @override
  VaultLockState build() => const VaultLockState(status: LockStatus.unlocked);

  void set(LockStatus status) => state = VaultLockState(status: status);
}

class _VideoPlatform extends VideoPlayerPlatform {
  final active = <int>{};
  final paused = <int>[];
  final seeks = <Duration>[];
  int mostActive = 0;
  int _next = 0;

  /// Playback reaches the end at once, like a seek next to it.
  bool endsOnPlay = false;
  int plays = 0;
  double volume = 1;
  final _events = <int, StreamController<VideoEvent>>{};

  @override
  Future<void> init() async {}

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    active.add(_next);
    if (active.length > mostActive) mostActive = active.length;
    return _next++;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) =>
      (_events[playerId] = StreamController<VideoEvent>()
            ..add(
              VideoEvent(
                eventType: VideoEventType.initialized,
                duration: const Duration(seconds: 60),
                size: const Size(1920, 1080),
              ),
            ))
          .stream;

  @override
  Future<void> dispose(int playerId) async {
    active.remove(playerId);
    unawaited(_events.remove(playerId)?.close());
  }

  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(
    int playerId,
    bool prevent,
  ) async {}

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async =>
      this.volume = volume;

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> play(int playerId) async {
    plays++;
    if (endsOnPlay) {
      _events[playerId]!.add(VideoEvent(eventType: VideoEventType.completed));
    }
  }

  @override
  Future<void> pause(int playerId) async => paused.add(playerId);

  @override
  Future<void> seekTo(int playerId, Duration position) async =>
      seeks.add(position);

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Widget buildView(int playerId) => SizedBox(key: ValueKey(playerId));
}

/// Records the request instead of touching storage.
class _Export implements VideoTrimController {
  _Export(this.trimmer);

  final FakeVideoTrimmer trimmer;
  TrimSource? source;
  TrimEdit? edit;
  bool? separate;
  bool? replace;
  TrimFailure? failure;

  @override
  Future<TrimResult> export({
    required TrimSource source,
    required TrimSourceInfo info,
    required TrimEdit edit,
    required bool separateFiles,
    required bool replaceOriginal,
    required TrimCancellation cancellation,
    void Function(double fraction)? onProgress,
    VoidCallback? onPublishing,
  }) async {
    this.source = source;
    this.edit = edit;
    separate = separateFiles;
    replace = replaceOriginal;
    final gate = trimmer.exportGate;
    if (gate != null) {
      cancellation.attach(() {
        gate.completeError(const TrimException(TrimFailure.cancelled));
      });
      await gate.future;
    }
    if (failure case final failure?) throw TrimException(failure);
    return TrimResult(
      clipCount: 1,
      original: replaceOriginal
          ? TrimOriginalOutcome.replaced
          : TrimOriginalOutcome.kept,
      vaultClips: [_video('clip')],
    );
  }
}

MediaItem _video(String id) => MediaItem(
      id: id,
      // Any file that exists: the players check before they open it.
      privatePath: 'pubspec.yaml',
      originalName: '$id.mp4',
      mimeType: 'video/mp4',
      isVideo: true,
      rating: 0,
      dateAdded: DateTime(2026),
      sizeBytes: 1,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late VideoPlayerPlatform originalPlatform;
  late _VideoPlatform platform;
  late FakeVideoTrimmer trimmer;
  late _Export export;
  late ProviderContainer container;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const orientation = MethodChannel('com.privi.app/orientation');
  const mediaStore = MethodChannel('com.privi.app/mediastore');

  setUp(() async {
    originalPlatform = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = platform = _VideoPlatform();
    messenger.setMockMethodCallHandler(orientation, (_) async => null);
    messenger.setMockMethodCallHandler(
      mediaStore,
      (call) async => call.method == 'isExternalStorageManager' ? true : null,
    );
    SharedPreferences.setMockInitialValues({'player_external': false});
    final preferences = await SharedPreferences.getInstance();
    trimmer = FakeVideoTrimmer();
    export = _Export(trimmer);
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        lockControllerProvider.overrideWith(_Lock.new),
        videoTrimmerProvider.overrideWithValue(trimmer),
        videoTrimControllerProvider.overrideWithValue(export),
      ],
    );
  });

  tearDown(() {
    container.dispose();
    VideoPlayerPlatform.instance = originalPlatform;
    messenger.setMockMethodCallHandler(orientation, null);
    messenger.setMockMethodCallHandler(mediaStore, null);
  });

  Future<void> show(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      ),
    );
  }

  /// Runs the silent first play and the throttled seeks to their end.
  Future<void> settle(WidgetTester tester, {int rounds = 3}) async {
    for (var round = 0; round < rounds; round++) {
      // Platform streams and file checks finish outside the fake clock.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      for (var frame = 0; frame < 10; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
  }

  /// The result stays inside a closure: returning it from here would await it.
  Future<Future<TrimResult?> Function()> open(
    WidgetTester tester, {
    Duration position = Duration.zero,
  }) async {
    final closed = Completer<TrimResult?>();
    await show(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => closed.complete(
              await Navigator.of(context).push<TrimResult>(
                MaterialPageRoute(
                  builder: (_) => TrimPage(
                    source: VaultTrimSource(_video('source')),
                    initialPosition: position,
                  ),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    return () => closed.future;
  }

  testWidgets('marks at the playhead, shows the real cut, and exports',
      (tester) async {
    final closed = await open(tester, position: const Duration(seconds: 12));
    expect(
      tester.widget<TextButton>(find.byKey(const Key('trim-export'))).onPressed,
      isNull,
    );

    await tester.tap(find.text('Set start'));
    await settle(tester);
    expect(find.text('1  00:10.00 – 01:00.00'), findsOneWidget);
    expect(find.text('00:10.00 / 01:00.00'), findsOneWidget);
    expect(find.text('Result 00:50.00'), findsOneWidget);
    expect(platform.seeks.last, const Duration(seconds: 10));

    await tester.tap(find.byKey(const Key('trim-export')));
    await settle(tester);
    expect(find.text('Merge into one video'), findsNothing);
    expect(find.textContaining('50 kB'), findsOneWidget);
    await tester.tap(find.byKey(const Key('trim-export-confirm')));
    await settle(tester);

    expect(export.replace, isFalse);
    expect(export.separate, isFalse);
    expect(export.edit!.keptRanges.single.start, const Duration(seconds: 10));
    expect((await closed())!.original, TrimOriginalOutcome.kept);
    expect(platform.active, isEmpty);
    expect(trimmer.closeCalls, 1);
  });

  testWidgets('offers separate files and replacing for several parts',
      (tester) async {
    await open(tester, position: const Duration(seconds: 20));
    await tester.tap(find.text('Split'));
    await settle(tester);
    await tester.tap(find.byTooltip('Next keyframe'));
    await settle(tester);
    await tester.tap(find.text('Set start'));
    await settle(tester);

    await tester.tap(find.byKey(const Key('trim-export')));
    await settle(tester);
    expect(
      find.text('The original moves to the Recycle Bin for 7 days.'),
      findsOneWidget,
    );
    await tester.tap(find.text('2 separate videos'));
    await tester.tap(find.text('Replace original'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('trim-export-confirm')));
    await settle(tester);
    expect(export.separate, isTrue);
    expect(export.replace, isTrue);
    expect(export.edit!.keptRanges, hasLength(2));
  });

  testWidgets('cancelling or failing keeps the cuts', (tester) async {
    await open(tester, position: const Duration(seconds: 12));
    await tester.tap(find.text('Set start'));
    await settle(tester);

    trimmer.exportGate = Completer<void>();
    await tester.tap(find.byKey(const Key('trim-export')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('trim-export-confirm')));
    await settle(tester);
    expect(find.text('Exporting…'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(find.text('Exporting…'), findsNothing);
    expect(find.text('1  00:10.00 – 01:00.00'), findsOneWidget);

    trimmer.exportGate = null;
    export.failure = TrimFailure.noSpace;
    await tester.tap(find.byKey(const Key('trim-export')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('trim-export-confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.text("There isn't enough free storage. The original is unchanged."),
      findsOneWidget,
    );
    expect(find.text('1  00:10.00 – 01:00.00'), findsOneWidget);
  });

  testWidgets('Back asks before dropping cuts', (tester) async {
    final closed = await open(tester, position: const Duration(seconds: 12));
    await tester.tap(find.text('Set start'));
    await settle(tester);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Discard cuts?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await settle(tester);
    expect(find.byType(TrimPage), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle(tester);
    await tester.tap(find.text('Discard'));
    await settle(tester);
    expect(find.byType(TrimPage), findsNothing);
    expect(await closed(), isNull);
  });

  testWidgets('locking stops the picture and keeps the cuts', (tester) async {
    await open(tester, position: const Duration(seconds: 12));
    await tester.tap(find.text('Set start'));
    await settle(tester);
    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    expect(find.byTooltip('Pause'), findsOneWidget);

    final lock = container.read(lockControllerProvider.notifier) as _Lock;
    lock.set(LockStatus.locked);
    await tester.pump();
    await tester.pump();
    expect(find.byTooltip('Play'), findsOneWidget);
    lock.set(LockStatus.unlocked);
    await settle(tester);
    expect(find.byTooltip('Play'), findsOneWidget);
    expect(find.text('1  00:10.00 – 01:00.00'), findsOneWidget);
  });

  for (final (reason, interrupt, resume) in [
    (
      'the vault locks',
      (_Lock lock) => lock.set(LockStatus.locked),
      (_Lock lock) => lock.set(LockStatus.unlocked),
    ),
    (
      'the app is left',
      (_) => TestWidgetsFlutterBinding.instance
          .handleAppLifecycleStateChanged(AppLifecycleState.inactive),
      (_) => TestWidgetsFlutterBinding.instance
          .handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    ),
  ]) {
    testWidgets('shows the first picture later when $reason while opening',
        (tester) async {
      final lock = container.read(lockControllerProvider.notifier) as _Lock;
      interrupt(lock);
      await open(tester, position: const Duration(seconds: 12));
      expect(platform.plays, 0);
      resume(lock);
      await settle(tester);
      expect(platform.plays, 1);
      expect(platform.volume, 1);
      expect(platform.seeks.last, const Duration(seconds: 12));
      expect(find.byTooltip('Play'), findsOneWidget);
    });
  }

  for (final (status, message) in [
    (
      TrimSourceStatus.unsupportedAudio,
      "This video's audio format can't be trimmed without re-encoding.",
    ),
    (TrimSourceStatus.unreadable, "This video can't be read."),
  ]) {
    testWidgets('explains ${status.name} without opening a player',
        (tester) async {
      trimmer.info = TrimSourceInfo(status: status);
      await open(tester);
      expect(find.text(message), findsOneWidget);
      expect(find.byKey(const Key('trim-export')), findsNothing);
      expect(platform.mostActive, 0);
    });
  }

  for (final (reason, info) in [
    ('length', const Duration(seconds: 65), 16 / 9),
    ('shape', const Duration(seconds: 60), 32 / 9),
  ].map(
    (it) => (
      it.$1,
      TrimSourceInfo(
        status: TrimSourceStatus.supported,
        duration: it.$2,
        aspectRatio: it.$3,
        audioTracks: 1,
      ),
    ),
  )) {
    testWidgets('refuses a file whose copy would have another $reason',
        (tester) async {
      trimmer.info = info;
      await open(tester);
      expect(
        find.text("This video format can't be trimmed without re-encoding."),
        findsOneWidget,
      );
      expect(find.byKey(const Key('trim-export')), findsNothing);
      expect(platform.active, isEmpty);
    });
  }

  testWidgets('opening at the end of a video settles on a still picture',
      (tester) async {
    platform.endsOnPlay = true;
    await open(tester, position: const Duration(seconds: 60));
    await settle(tester);
    expect(platform.plays, 1);
    expect(platform.volume, 1);
    expect(platform.seeks.last, const Duration(milliseconds: 59800));
    final seeks = platform.seeks.length;
    await settle(tester);
    expect(platform.seeks, hasLength(seeks));
  });

  testWidgets('fits a small phone in both orientations', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final size in const [Size(320, 568), Size(568, 320)]) {
      tester.view.physicalSize = size;
      await open(tester, position: const Duration(seconds: 20));
      await tester.tap(find.byKey(const ValueKey('trim-segment-0')));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    }
  });

  testWidgets('dragging an edge commits a snapped cut', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(640, 900);
    addTearDown(tester.view.reset);
    await open(tester);
    final timeline = tester.getRect(find.byKey(const Key('trim-timeline')));
    // 600 px for 60 s, so 10 px is one second.
    final drag = await tester.startGesture(
      timeline.centerLeft + const Offset(4, 0),
    );
    await drag.moveBy(const Offset(40, 0));
    await drag.moveBy(const Offset(140, 0));
    await drag.up();
    await settle(tester);
    expect(find.text('1  00:20.00 – 01:00.00'), findsOneWidget);
  });

  for (final entry in ['viewer', 'playlist']) {
    testWidgets('$entry frees its player for the editor and plays the clip',
        (tester) async {
      final items = [_video('one'), _video('two')];
      await show(
        tester,
        entry == 'viewer'
            ? ViewerScreen(items: items, initialIndex: 0)
            : PlayerScreen(items: items, shuffle: false),
      );
      // Short enough that the controls have not hidden themselves yet.
      await settle(tester, rounds: 2);
      // The playlist keeps one preloaded player besides the current one.
      final before = platform.mostActive;
      await tester.ensureVisible(find.byTooltip('Trim'));
      final trim = tester.getCenter(find.byTooltip('Trim'));
      await tester.tapAt(trim);
      await tester.tapAt(trim);
      await settle(tester);
      expect(find.byType(TrimPage, skipOffstage: false), findsOneWidget);
      expect(platform.active, hasLength(1));
      expect(platform.mostActive, before);

      await tester.tap(find.byTooltip('Next keyframe'));
      await settle(tester);
      await tester.tap(find.text('Set start'));
      await settle(tester);
      await tester.tap(find.byKey(const Key('trim-export')));
      await settle(tester);
      await tester.tap(find.text('Replace original'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('trim-export-confirm')));
      await settle(tester);

      expect((export.source! as VaultTrimSource).item.id, 'one');
      expect(find.byType(TrimPage), findsNothing);
      expect(platform.active, isNotEmpty);
      if (entry == 'playlist') {
        final playlist = container.read(playerControllerProvider).playlist!;
        expect(playlist.items.map((item) => item.id), ['clip', 'two']);
      } else {
        expect(items.map((item) => item.id), ['clip', 'two']);
      }
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
      expect(platform.active, isEmpty);
    });
  }
}
