import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privi/application/lock/lock_controller.dart';
import 'package:privi/application/player/picture_in_picture_controller.dart';
import 'package:privi/application/player/player_controller.dart';
import 'package:privi/application/providers.dart';
import 'package:privi/core/l10n.dart';
import 'package:privi/core/theme/app_theme.dart';
import 'package:privi/data/services/playback_orientation_service.dart';
import 'package:privi/domain/enums.dart';
import 'package:privi/domain/models/media_item.dart';
import 'package:privi/presentation/player/player_screen.dart';
import 'package:privi/presentation/player/video_player_surface.dart';
import 'package:privi/presentation/player/video_presentation_session.dart';
import 'package:privi/presentation/viewer/viewer_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

class _UnlockedLock extends LockController {
  @override
  VaultLockState build() => const VaultLockState(status: LockStatus.unlocked);
}

class _VideoPlatform extends VideoPlayerPlatform {
  int _nextId = 0;
  final pauses = <int>[];
  final plays = <int>[];

  @override
  Future<void> init() async {}

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async =>
      _nextId++;

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => Stream.value(
        VideoEvent(
          eventType: VideoEventType.initialized,
          duration: const Duration(minutes: 1),
          size: const Size(1920, 1080),
        ),
      );

  @override
  Future<void> dispose(int playerId) async {}

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(
    int playerId,
    bool preventsDisplaySleepDuringVideoPlayback,
  ) async {}

  @override
  Future<void> play(int playerId) async => plays.add(playerId);

  @override
  Future<void> pause(int playerId) async => pauses.add(playerId);

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Widget buildView(int playerId) => SizedBox(key: ValueKey(playerId));
}

class _Orientation extends PlaybackOrientationService {
  final calls = <String>[];
  @override
  Future<void> begin() async {
    calls.add('begin');
  }

  @override
  Future<void> setMode(String mode) async {
    calls.add(mode);
  }

  @override
  Future<void> restore() async {
    calls.add('restore');
  }
}

class _Pip extends PictureInPictureController {
  @override
  PictureInPictureState build() => const PictureInPictureState();

  @override
  void bind({
    required Object owner,
    required String mediaId,
    required VideoPlayerController controller,
    Rect? Function()? sourceRect,
  }) {}

  @override
  void unbind(Object owner) {}

  @override
  void releaseController(VideoPlayerController controller) {}

  @override
  Future<bool> playIfAllowed({
    required VideoPlayerController controller,
    required String mediaId,
  }) async {
    await controller.play();
    return true;
  }
}

class _Session extends ConsumerStatefulWidget {
  const _Session({required this.video});
  final VideoPlayerController video;
  @override
  ConsumerState<_Session> createState() => _SessionState();
}

class _SessionState extends ConsumerState<_Session>
    with VideoPresentationSession<_Session> {
  @override
  void dispose() {
    disposeVideoPresentation();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bindVideoPresentation(widget.video, '/preview-not-requested.mp4');
    return Scaffold(
      body: Stack(
        children: [
          videoViewportWithLifecycle(
            controller: widget.video,
            mediaId: 'test-video',
            fitMode: VideoFitMode.bestFit,
            onTap: () {},
            onFastForwardStarted: () {},
          ),
          if (videoChromeAllowed) videoSessionTopActions(),
          if (videoChromeAllowed)
            Align(
              alignment: Alignment.bottomCenter,
              child: IconButton(
                tooltip: context.l10n.rotateClockwise,
                onPressed: rotateMediaClockwise,
                icon: const Icon(Icons.rotate_right),
              ),
            ),
          if (videoTouchLocked) videoUnlockControl(),
        ],
      ),
    );
  }
}

void main() {
  testWidgets(
      'sensor default and axis lock survive media changes and restore on exit',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final originalPlatform = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = _VideoPlatform();
    addTearDown(() => VideoPlayerPlatform.instance = originalPlatform);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final orientation = _Orientation();
    final original = PlaybackOrientationService.instance;
    PlaybackOrientationService.instance = orientation;
    addTearDown(() => PlaybackOrientationService.instance = original);
    final videos = [
      VideoPlayerController.networkUrl(
        Uri.parse('https://example.com/first.mp4'),
      ),
      VideoPlayerController.networkUrl(
        Uri.parse('https://example.com/second.mp4'),
      ),
    ];
    addTearDown(() async {
      for (final video in videos) {
        await video.dispose();
      }
    });
    Widget app(int index) => ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(preferences),
            pictureInPictureControllerProvider.overrideWith(_Pip.new),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: _Session(video: videos[index]),
          ),
        );
    await tester.pumpWidget(app(0));
    await tester.pumpAndSettle();
    expect(orientation.calls, ['begin', 'auto']);
    await tester.tap(find.byTooltip('Lock current orientation'));
    await tester.pumpAndSettle();
    expect(orientation.calls.last, 'sensorPortrait');
    expect(
      preferences.getString('player_last_locked_orientation'),
      'sensorPortrait',
    );
    await tester.tap(find.byTooltip('Rotate 90°'));
    await tester.pump();
    expect(
      tester
          .widget<RotatedBox>(find.byKey(const Key('video-rotated-box')))
          .quarterTurns,
      1,
    );
    await tester.pumpWidget(app(1));
    await tester.pumpAndSettle();
    expect(orientation.calls, ['begin', 'auto', 'sensorPortrait']);
    expect(
      tester
          .widget<RotatedBox>(find.byKey(const Key('video-rotated-box')))
          .quarterTurns,
      1,
    );
    for (var expectedTurns = 2; expectedTurns <= 4; expectedTurns++) {
      await tester.tap(find.byTooltip('Rotate 90°'));
      await tester.pump();
      final box = tester.widget<RotatedBox>(
        find.byKey(const Key('video-rotated-box')),
      );
      expect(box.quarterTurns, expectedTurns % 4);
    }
    await tester.tap(find.byTooltip('Lock touch controls'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Unlock orientation'), findsNothing);
    expect(find.byKey(const Key('video-unlock-touch')), findsOneWidget);
    await tester.tap(find.byKey(const Key('video-unlock-touch')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Unlock orientation'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(orientation.calls.last, 'restore');
  });

  testWidgets('opening settings pauses playing video in Viewer',
      (tester) async {
    final originalPlatform = VideoPlayerPlatform.instance;
    final platform = _VideoPlatform();
    VideoPlayerPlatform.instance = platform;
    addTearDown(() => VideoPlayerPlatform.instance = originalPlatform);

    final orientation = _Orientation();
    final originalOrientation = PlaybackOrientationService.instance;
    PlaybackOrientationService.instance = orientation;
    addTearDown(
      () => PlaybackOrientationService.instance = originalOrientation,
    );

    SharedPreferences.setMockInitialValues({'player_external': false});
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        lockControllerProvider.overrideWith(_UnlockedLock.new),
        pictureInPictureControllerProvider.overrideWith(_Pip.new),
      ],
    );
    addTearDown(container.dispose);

    final stubPath = File('test/fixtures/video_stub.mp4').absolute.path;
    final videoItem = MediaItem(
      id: 'vid-1',
      privatePath: stubPath,
      originalName: 'vid-1.mp4',
      mimeType: 'video/mp4',
      isVideo: true,
      rating: 0,
      dateAdded: DateTime(2026),
      sizeBytes: 1,
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ViewerScreen(
            items: [videoItem],
            initialIndex: 0,
            albumId: 'album-1',
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    for (var i = 0; i < 8; i++) {
      await tester.pump();
    }
    expect(platform.plays.length, 1);

    await tester.tap(find.byTooltip('Player settings'));
    await tester.pumpAndSettle();
    expect(platform.pauses.length, greaterThanOrEqualTo(1));
    expect(find.text('Use current frame as album cover'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('opening settings pauses playing video in Player',
      (tester) async {
    final originalPlatform = VideoPlayerPlatform.instance;
    final platform = _VideoPlatform();
    VideoPlayerPlatform.instance = platform;
    addTearDown(() => VideoPlayerPlatform.instance = originalPlatform);

    final orientation = _Orientation();
    final originalOrientation = PlaybackOrientationService.instance;
    PlaybackOrientationService.instance = orientation;
    addTearDown(
      () => PlaybackOrientationService.instance = originalOrientation,
    );

    SharedPreferences.setMockInitialValues({'player_external': false});
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        lockControllerProvider.overrideWith(_UnlockedLock.new),
        pictureInPictureControllerProvider.overrideWith(_Pip.new),
      ],
    );
    addTearDown(container.dispose);

    final stubPath = File('test/fixtures/video_stub.mp4').absolute.path;
    final videoItem = MediaItem(
      id: 'vid-1',
      privatePath: stubPath,
      originalName: 'vid-1.mp4',
      mimeType: 'video/mp4',
      isVideo: true,
      rating: 0,
      dateAdded: DateTime(2026),
      sizeBytes: 1,
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlayerScreen(
            items: [videoItem],
            albumId: 'album-1',
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    for (var i = 0; i < 8; i++) {
      await tester.pump();
    }
    expect(container.read(playerControllerProvider).playing, isTrue);
    final playsBeforeSettings = platform.plays.length;
    final pausesBeforeSettings = platform.pauses.length;

    await tester.tap(find.byTooltip('Player settings'));
    await tester.pumpAndSettle();
    expect(container.read(playerControllerProvider).playing, isFalse);
    expect(platform.pauses.length, greaterThan(pausesBeforeSettings));
    expect(find.text('Use current frame as album cover'), findsOneWidget);

    await tester.tap(find.text('Shuffle'));
    await tester.pump();
    expect(platform.plays.length, playsBeforeSettings);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
