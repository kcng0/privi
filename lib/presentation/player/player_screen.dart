import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../application/lock/lock_controller.dart';
import '../../application/media/rating_controller.dart';
import '../../application/media/video_trim_controller.dart';
import '../../application/player/external_player_coordinator.dart';
import '../../application/player/picture_in_picture_controller.dart';
import '../../application/player/player_controller.dart';
import '../../application/providers.dart';
import '../../application/settings/settings_controller.dart';
import '../../core/l10n.dart';
import '../../data/services/playback/vault_video_player.dart';
import '../../domain/enums.dart';
import '../../domain/models/media_item.dart';
import '../common/keep_vault_unlocked.dart';
import '../trim/open_trim_editor.dart';
import 'video_playback_speed.dart';
import 'video_player_controls.dart';
import 'video_player_surface.dart';
import 'video_presentation_session.dart';

typedef VideoFileProbe = Future<bool> Function(String path);

Future<bool> _probeVideoFile(String path) => File(path).exists();

/// Playlist player (built-in slideshow + video, external hand-off for VLC).
/// See docs/02-design/screens/05-player.md.
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({
    super.key,
    required this.items,
    this.shuffle,
    this.startItemId,
    this.title = 'Playing',
    this.videoFileProbe = _probeVideoFile,
  });

  final List<MediaItem> items;
  final bool? shuffle;
  final String? startItemId;
  final String title;
  final VideoFileProbe videoFileProbe;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen>
    with VideoPresentationSession<PlayerScreen> {
  VideoPlayerController? _video;
  String? _videoItemId;
  VideoPlayerController? _nextVideo;
  String? _nextVideoId;
  Future<void> _videoOperations = Future<void>.value();
  int _videoRequest = 0;
  int _preloadRequest = 0;
  String? _requestedVideoItemId;
  bool? _requestedVideoPlaying;
  String? _videoError;
  String? _videoErrorItemId;
  String? _completedForId;
  bool _chrome = true;
  bool _programmaticPopAllowed = false;
  VideoFitMode _fitMode = VideoFitMode.fit;
  double _playbackSpeed = 1;
  bool _muted = false;
  bool _looping = false;
  bool? _lastImmersive;
  final Map<String, int> _ratingOverrides = {};

  /// The editor owns the only decoder while it is open.
  bool _trimming = false;

  /// Where the current video continues after the trim editor closes.
  Duration? _resumeAt;

  @override
  void initState() {
    super.initState();
    _playbackSpeed = ref.read(settingsControllerProvider).playerPlaybackSpeed;
    _fitMode = ref.read(settingsControllerProvider).playerFitMode;
    unawaited(VideoSystemUi.apply(false));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(playerControllerProvider.notifier).start(
            items: widget.items,
            shuffle: widget.shuffle,
            startItemId: widget.startItemId,
          );
    });
  }

  @override
  void dispose() {
    _videoRequest++;
    _preloadRequest++;
    final c = _video;
    _video = null;
    _videoItemId = null;
    _completedForId = null;
    if (c != null) {
      unawaited(_disposeController(c));
    }
    final n = _nextVideo;
    _nextVideo = null;
    _nextVideoId = null;
    if (n != null) {
      unawaited(_disposeController(n));
    }
    unawaited(VideoSystemUi.restore());
    disposeVideoPresentation();
    super.dispose();
  }

  bool _isLandscape(BuildContext context) =>
      MediaQuery.orientationOf(context) == Orientation.landscape;

  void _syncSystemUi(bool immersive) {
    if (_lastImmersive == immersive) return;
    _lastImmersive = immersive;
    unawaited(VideoSystemUi.apply(immersive));
  }

  Future<void> _toggleOrientation(BuildContext context) =>
      chooseVideoOrientation();

  int _ratingFor(MediaItem item) => _ratingOverrides[item.id] ?? item.rating;

  void _setRating(MediaItem item, int rating) {
    unawaited(
      ref.read(ratingControllerProvider.notifier).setRating(item.id, rating),
    );
    setState(() => _ratingOverrides[item.id] = rating);
  }

  Future<void> _chooseFit() async {
    final selected = await showVideoFitModeSheet(context, current: _fitMode);
    if (selected != null && mounted) {
      await ref
          .read(settingsControllerProvider.notifier)
          .setPlayerFitMode(selected);
      if (mounted) setState(() => _fitMode = selected);
    }
  }

  Future<void> _setPlaybackSpeed(double speed) async {
    final video = _video;
    if (video == null) throw StateError('There is no active video.');
    final settings = ref.read(settingsControllerProvider.notifier);
    await updateVideoPlaybackSpeed(
      controller: video,
      speed: speed,
      previousSpeed: _playbackSpeed,
      isCurrent: () => mounted && identical(_video, video),
      persist: () => settings.setPlayerPlaybackSpeed(speed),
    );
    if (mounted) setState(() => _playbackSpeed = speed);
  }

  void _setMuted(bool muted) {
    setState(() => _muted = muted);
    final video = _video;
    if (video != null) unawaited(video.setVolume(muted ? 0 : 1));
  }

  Future<void> _seekTo(Duration position) async {
    final video = _video;
    if (video != null) await video.seekTo(position);
  }

  Future<void> _openSettings(PlayerUiState ui) async {
    final settings = ref.read(settingsControllerProvider);
    final item = ui.current;
    await showVideoSettingsSheet(
      context,
      advanced: videoAdvanced,
      controller: _video,
      defaultOrientation: settings.playerDefaultOrientation,
      onDefaultOrientationChanged: (mode) => unawaited(
        ref
            .read(settingsControllerProvider.notifier)
            .setPlayerDefaultOrientation(mode),
      ),
      seekSeconds: settings.playerSeekSeconds,
      onSeekSecondsChanged: (seconds) => unawaited(
        ref
            .read(settingsControllerProvider.notifier)
            .setPlayerSeekSeconds(seconds),
      ),
      dragSeekSeconds: settings.playerDragSeekSeconds,
      onDragSeekSecondsChanged: (seconds) => unawaited(
        ref
            .read(settingsControllerProvider.notifier)
            .setPlayerDragSeekSeconds(seconds),
      ),
      playbackSpeed: _playbackSpeed,
      onPlaybackSpeedChanged: _setPlaybackSpeed,
      muted: _muted,
      onMutedChanged: _setMuted,
      looping: _looping,
      onLoopingChanged: (looping) {
        setState(() => _looping = looping);
        final video = _video;
        if (video != null) unawaited(video.setLooping(looping));
      },
      shuffle: ui.playlist?.shuffle,
      onShuffleChanged: (value) {
        if (value != ref.read(playerControllerProvider).playlist?.shuffle) {
          ref.read(playerControllerProvider.notifier).toggleShuffle();
        }
      },
      rating: item == null ? null : _ratingFor(item),
      onRatingChanged:
          item == null ? null : (rating) => _setRating(item, rating),
    );
  }

  Future<void> _configureVideo(
    VideoPlayerController controller, {
    required bool playing,
    required int request,
    required String itemId,
  }) async {
    bool current() => _isCurrentVideoRequest(request, itemId);
    await controller.setLooping(_looping);
    if (!current()) return;
    await controller.setVolume(_muted ? 0 : 1);
    if (!current()) return;
    await controller.setPlaybackSpeed(_playbackSpeed);
    if (!current()) return;
    final resumeAt = _resumeAt;
    _resumeAt = null;
    if (resumeAt != null) await controller.seekTo(resumeAt);
    if (!current()) return;
    if (playing) {
      await playVideoWhenAllowed(controller, itemId, isCurrent: current);
    }
  }

  void _toggleVideoPlayPause() {
    final ui = ref.read(playerControllerProvider);
    if (_video?.value.isPlaying == false && ui.playing) {
      // A lifecycle pause leaves the playlist cursor intact. The next explicit
      // Play should resume once, even if the playlist was already marked playing.
      _requestVideoSync(ui.current, true);
    } else {
      ref.read(playerControllerProvider.notifier).togglePlayPause();
    }
  }

  Future<void> _enqueueVideoOperation(Future<void> Function() operation) {
    final scheduled = _videoOperations.then((_) => operation());
    _videoOperations = scheduled.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'Privi video playback',
          ),
        );
      },
    );
    return _videoOperations;
  }

  void _requestVideoSync(MediaItem? item, bool playing) {
    if (_trimming) return;
    _requestedVideoItemId = item?.id;
    _requestedVideoPlaying = playing;
    final request = ++_videoRequest;
    _preloadRequest++;
    unawaited(_enqueueVideoOperation(() => _syncVideo(request, item, playing)));
  }

  void _ensureVideoSync(MediaItem item, bool playing) {
    if (_requestedVideoItemId == item.id && _requestedVideoPlaying == playing) {
      return;
    }
    _requestVideoSync(item, playing);
  }

  bool _isCurrentVideoRequest(int request, String? itemId) {
    if (!mounted || request != _videoRequest) return false;
    return ref.read(playerControllerProvider).current?.id == itemId;
  }

  bool _isCurrentPreloadRequest(
    int request, {
    required String currentItemId,
    required String nextItemId,
  }) {
    if (!mounted || request != _preloadRequest) return false;
    final playlist = ref.read(playerControllerProvider).playlist;
    return playlist?.current?.id == currentItemId &&
        playlist?.peekNext()?.id == nextItemId;
  }

  void _clearVideoError() {
    if (_videoError == null && _videoErrorItemId == null) return;
    setState(() {
      _videoError = null;
      _videoErrorItemId = null;
    });
  }

  void _showVideoError(
    int request,
    String itemId,
    Object error,
    StackTrace stackTrace,
  ) {
    debugPrint('video playback failed for $itemId: $error\n$stackTrace');
    if (!_isCurrentVideoRequest(request, itemId)) return;
    setState(() {
      _videoError = error.toString();
      _videoErrorItemId = itemId;
    });
  }

  Future<void> _syncVideo(int request, MediaItem? item, bool playing) async {
    final itemId = item?.id;
    if (!_isCurrentVideoRequest(request, itemId)) return;
    _clearVideoError();

    if (item == null || !item.isVideo) {
      await _disposeVideo();
      if (!_isCurrentVideoRequest(request, itemId)) return;
      await _disposeNextVideo();
      return;
    }
    final external = ref.read(settingsControllerProvider).playerExternal &&
        ref.read(externalPlayerCoordinatorProvider).supported;
    if (external) {
      await _disposeVideo();
      if (!_isCurrentVideoRequest(request, itemId)) return;
      await _disposeNextVideo();
      return;
    }
    if (_videoItemId == item.id && _video != null) {
      final currentVideo = _video!;
      try {
        if (playing && !currentVideo.value.isPlaying) {
          if (_completedForId == item.id) {
            _completedForId = null;
            await currentVideo.seekTo(Duration.zero);
          }
          if (!_isCurrentVideoRequest(request, item.id)) return;
          await currentVideo.setPlaybackSpeed(_playbackSpeed);
          await playVideoWhenAllowed(
            currentVideo,
            item.id,
            isCurrent: () => _isCurrentVideoRequest(request, item.id),
          );
        } else if (!playing && currentVideo.value.isPlaying) {
          await currentVideo.pause();
        }
      } catch (error, stackTrace) {
        _showVideoError(request, item.id, error, stackTrace);
        return;
      }
      if (_isCurrentVideoRequest(request, item.id)) _schedulePreload();
      return;
    }

    // Promote preloaded controller for seamless advance (shuffle / next).
    if (_nextVideoId == item.id && _nextVideo != null) {
      final previous = _video;
      final candidate = _nextVideo!;
      _nextVideo = null;
      _nextVideoId = null;
      _completedForId = null;
      try {
        if (playing) await candidate.seekTo(Duration.zero);
        if (!_isCurrentVideoRequest(request, item.id)) {
          await _disposeController(candidate);
          return;
        }
        await _configureVideo(
          candidate,
          playing: playing,
          request: request,
          itemId: item.id,
        );
      } catch (error, stackTrace) {
        await _disposeController(candidate);
        _showVideoError(request, item.id, error, stackTrace);
        return;
      }
      if (!_isCurrentVideoRequest(request, item.id)) {
        await _disposeController(candidate);
        return;
      }
      candidate.addListener(() {
        if (!mounted) return;
        _maybeAdvanceOnVideoEnd(candidate, item.id);
      });
      setState(() {
        _video = candidate;
        _videoItemId = item.id;
      });
      if (previous != null) await _disposeController(previous);
      if (_isCurrentVideoRequest(request, item.id)) _schedulePreload();
      return;
    }

    await _disposeNextVideo();
    if (!_isCurrentVideoRequest(request, item.id)) return;
    await _disposeVideo();
    if (!_isCurrentVideoRequest(request, item.id)) return;
    final file = File(item.privatePath);
    if (!await widget.videoFileProbe(item.privatePath)) {
      _showVideoError(
        request,
        item.id,
        StateError('Video file does not exist: ${item.privatePath}'),
        StackTrace.current,
      );
      return;
    }
    if (!_isCurrentVideoRequest(request, item.id)) return;

    final candidate = VaultVideoPlayerController.file(
      file,
      videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: true),
    );
    try {
      await candidate.initialize();
      if (!_isCurrentVideoRequest(request, item.id)) {
        await _disposeController(candidate);
        return;
      }
      await _configureVideo(
        candidate,
        playing: playing,
        request: request,
        itemId: item.id,
      );
    } catch (error, stackTrace) {
      await _disposeController(candidate);
      _showVideoError(request, item.id, error, stackTrace);
      return;
    }
    if (!_isCurrentVideoRequest(request, item.id)) {
      await _disposeController(candidate);
      return;
    }
    candidate.addListener(() {
      if (!mounted) return;
      _maybeAdvanceOnVideoEnd(candidate, item.id);
    });
    setState(() {
      _video = candidate;
      _videoItemId = item.id;
    });
    _schedulePreload();
  }

  Future<void> _disposeController(VideoPlayerController controller) async {
    releaseVideoPlayback(controller);
    try {
      await controller.pause();
    } catch (error, stackTrace) {
      debugPrint('pause video during disposal failed: $error\n$stackTrace');
    }
    try {
      await controller.dispose();
    } catch (error, stackTrace) {
      debugPrint('dispose video failed: $error\n$stackTrace');
    }
  }

  Future<void> _disposeVideo() async {
    detachVideoPresentation();
    final c = _video;
    _video = null;
    _videoItemId = null;
    _completedForId = null;
    if (c != null) await _disposeController(c);
  }

  Future<void> _disposeNextVideo() async {
    final c = _nextVideo;
    _nextVideo = null;
    _nextVideoId = null;
    if (c != null) await _disposeController(c);
  }

  void _schedulePreload() {
    final request = ++_preloadRequest;
    unawaited(_enqueueVideoOperation(() => _preloadNext(request)));
  }

  /// Warm the next playlist video so shuffle advances with less black-screen gap.
  Future<void> _preloadNext(int request) async {
    if (!mounted || request != _preloadRequest) return;
    final ui = ref.read(playerControllerProvider);
    final pl = ui.playlist;
    final currentItemId = pl?.current?.id;
    if (pl == null || !pl.hasNext) {
      await _disposeNextVideo();
      return;
    }
    final nextItem = pl.peekNext();
    if (nextItem == null || !nextItem.isVideo) {
      await _disposeNextVideo();
      return;
    }
    if (currentItemId == null) return;
    if (_nextVideoId == nextItem.id && _nextVideo != null) return;

    await _disposeNextVideo();
    if (!_isCurrentPreloadRequest(
      request,
      currentItemId: currentItemId,
      nextItemId: nextItem.id,
    )) {
      return;
    }
    final external = ref.read(settingsControllerProvider).playerExternal &&
        ref.read(externalPlayerCoordinatorProvider).supported;
    if (external) return;

    final file = File(nextItem.privatePath);
    if (!await widget.videoFileProbe(nextItem.privatePath)) return;
    if (!_isCurrentPreloadRequest(
      request,
      currentItemId: currentItemId,
      nextItemId: nextItem.id,
    )) {
      return;
    }
    final candidate = VaultVideoPlayerController.file(
      file,
      videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: true),
    );
    try {
      await candidate.initialize();
      if (!_isCurrentPreloadRequest(
        request,
        currentItemId: currentItemId,
        nextItemId: nextItem.id,
      )) {
        await _disposeController(candidate);
        return;
      }
      await candidate.pause();
      await candidate.setVolume(_muted ? 0 : 1);
      await candidate.setPlaybackSpeed(_playbackSpeed);
      if (!_isCurrentPreloadRequest(
        request,
        currentItemId: currentItemId,
        nextItemId: nextItem.id,
      )) {
        await _disposeController(candidate);
        return;
      }
      _nextVideo = candidate;
      _nextVideoId = nextItem.id;
    } catch (error, stackTrace) {
      await _disposeController(candidate);
      debugPrint(
        'preload next video failed for ${nextItem.id}: '
        '$error\n$stackTrace',
      );
    }
  }

  Future<void> _cancelVideoOperationsAndDispose() {
    _videoRequest++;
    _preloadRequest++;
    return _enqueueVideoOperation(() async {
      await _disposeVideo();
      await _disposeNextVideo();
    });
  }

  Future<void> _trim() async {
    final item = ref.read(playerControllerProvider).current;
    if (item == null || _trimming) return;
    final position = _video?.value.position ?? Duration.zero;
    setState(() => _trimming = true);
    await _cancelVideoOperationsAndDispose();
    if (!mounted) return;
    unawaited(VideoSystemUi.apply(false));
    final result = await openTrimEditor(
      context,
      ref,
      source: VaultTrimSource(
        item.copyWith(rating: _ratingFor(item)),
      ),
      initialPosition: position,
    );
    if (!mounted) return;
    setState(() => _trimming = false);
    _lastImmersive = null;
    if (result?.original == TrimOriginalOutcome.replaced) {
      ref
          .read(playerControllerProvider.notifier)
          .replaceItem(item.id, result!.vaultClips);
    }
    final ui = ref.read(playerControllerProvider);
    if (ui.current?.id == item.id) _resumeAt = position;
    _requestVideoSync(ui.current, ui.playing);
  }

  void _toggleChrome() {
    if (videoChromeAllowed) setState(() => _chrome = !_chrome);
  }

  void _hideChrome() {
    if (_chrome && videoChromeAllowed) setState(() => _chrome = false);
  }

  void _maybeAdvanceOnVideoEnd(VideoPlayerController c, String itemId) {
    if (!videoMayAdvance ||
        !identical(_video, c) ||
        _videoItemId != itemId ||
        ref.read(playerControllerProvider).current?.id != itemId ||
        _looping ||
        videoPipGranted ||
        videoAdvanced?.value.abLoopEnd != null) {
      return;
    }
    if (!ref.read(playerControllerProvider).playing) return;
    if (_completedForId == itemId) return;
    if (!videoPlaybackEnded(c.value)) return;
    _completedForId = itemId;
    // ignore: discarded_futures
    ref.read(playerControllerProvider.notifier).onItemCompleted();
  }

  void _exitPlayer() {
    ref.read(playerControllerProvider.notifier).stop();
    if (!mounted) return;
    setState(() {
      _chrome = false;
      _programmaticPopAllowed = true;
    });
    // PopScope's canPop value is updated by the rebuild above. Wait for that
    // frame before issuing the programmatic pop from the visible back button.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(pictureInPictureControllerProvider);
    final ui = ref.watch(playerControllerProvider);
    final item = ui.current;
    final pl = ui.playlist;
    final landscape = _isLandscape(context);
    final builtInVideo = item?.isVideo == true &&
        _video != null &&
        _videoItemId == item?.id &&
        _video!.value.isInitialized;
    final videoControlsAllowed = item?.isVideo == true &&
        videoChromeAllowed &&
        ref.watch(lockControllerProvider.select((lock) => lock.status)) ==
            LockStatus.unlocked;
    final immersive = shouldHideSystemUiForBuiltInVideo(builtInVideo);
    _syncSystemUi(immersive);
    if (builtInVideo) {
      bindVideoPresentation(_video!, item!.privatePath);
    }

    // Keep video engine in sync with playlist cursor.
    ref.listen(playerControllerProvider, (prev, next) {
      _requestVideoSync(next.current, next.playing);
    });
    if (item?.isVideo == true &&
        _videoItemId != item?.id &&
        _videoErrorItemId != item?.id) {
      _ensureVideoSync(item!, ui.playing);
    }

    return KeepVaultUnlocked(
      child: PopScope(
        canPop: item?.isVideo == true || !_chrome || _programmaticPopAllowed,
        onPopInvokedWithResult: (didPop, _) async {
          if (!didPop) {
            if (mounted && _chrome) setState(() => _chrome = false);
            return;
          }
          ref.read(playerControllerProvider.notifier).stop();
          await _cancelVideoOperationsAndDispose();
        },
        child: AutoHideVideoControls(
          enabled: item?.isVideo == true,
          visible: _chrome && videoChromeAllowed,
          onHide: _hideChrome,
          child: Scaffold(
            backgroundColor: Colors.black,
            body: Stack(
              fit: StackFit.expand,
              children: [
                if (item == null)
                  Center(
                    child: Text(
                      context.l10n.emptyPlaylist,
                      style: const TextStyle(color: Colors.white54),
                    ),
                  )
                else if (item.isVideo)
                  _buildVideo(item, ui)
                else
                  _buildImage(item),
                if (videoControlsAllowed)
                  VideoControlsTransition(
                    key: ObjectKey(_video),
                    visible: _chrome,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (builtInVideo) _centerVideoControls(),
                        _topBar(ui, pl?.positionDisplay ?? 0, pl?.length ?? 0),
                        if (builtInVideo)
                          _videoBottomBar(ui, landscape)
                        else
                          _bottomBar(ui, landscape),
                      ],
                    ),
                  ),
                if (videoTouchLocked && !videoPipGranted) videoUnlockControl(),
                if (item?.isVideo != true && _chrome && videoChromeAllowed)
                  _topBar(ui, pl?.positionDisplay ?? 0, pl?.length ?? 0),
                if (item?.isVideo != true && _chrome && videoChromeAllowed)
                  _bottomBar(ui, landscape),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImage(MediaItem item) {
    final file = File(item.privatePath);
    if (!file.existsSync()) {
      return const Center(
        child: Icon(Icons.broken_image, color: Colors.white38, size: 64),
      );
    }
    return GestureDetector(
      onTap: _toggleChrome,
      child: InteractiveViewer(
        child: Center(child: Image.file(file, fit: BoxFit.contain)),
      ),
    );
  }

  Widget _buildVideo(MediaItem item, PlayerUiState ui) {
    if (ui.externalHandedOff) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.open_in_new, color: Colors.white54, size: 48),
            const SizedBox(height: 12),
            Text(
              context.l10n.openedExternalPlayer,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () =>
                  ref.read(playerControllerProvider.notifier).next(),
              child: Text(context.l10n.next),
            ),
          ],
        ),
      );
    }
    if (_videoErrorItemId == item.id && _videoError != null) {
      return GestureDetector(
        onTap: _toggleChrome,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: Colors.white54,
                  size: 48,
                ),
                const SizedBox(height: 12),
                Text(
                  context.l10n.errorWithDetails(_videoError!),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    _clearVideoError();
                    _requestVideoSync(item, ui.playing);
                  },
                  child: Text(context.l10n.retry),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final c = _video;
    if (c == null || _videoItemId != item.id || !c.value.isInitialized) {
      return GestureDetector(
        onTap: _toggleChrome,
        child: const Center(
          child: CircularProgressIndicator(color: Colors.white54),
        ),
      );
    }
    return videoViewportWithLifecycle(
      controller: c,
      mediaId: item.id,
      fitMode: _fitMode,
      onTap: _toggleChrome,
      onFastForwardStarted: _hideChrome,
    );
  }

  Widget _topBar(PlayerUiState ui, int pos, int total) {
    final title = ui.current?.originalName ?? widget.title;
    return Align(
      alignment: Alignment.topCenter,
      child: SafeArea(
        child: Material(
          color: Colors.black54,
          child: SizedBox(
            height: kToolbarHeight,
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: _exitPlayer,
                  ),
                  Expanded(
                    child: Text(
                      '$title · $pos/$total',
                      maxLines: 1,
                      style: const TextStyle(color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (_video != null)
                    videoSessionTopActions(compact: constraints.maxWidth < 320),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(PlayerUiState ui, bool landscape) {
    final pl = ui.playlist;

    return Align(
      alignment: Alignment.bottomCenter,
      child: SafeArea(
        child: Material(
          color: Colors.black54,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      iconSize: 32,
                      color: Colors.white,
                      tooltip: context.l10n.previousMedia,
                      onPressed: pl?.hasPrev == true
                          ? () =>
                              ref.read(playerControllerProvider.notifier).prev()
                          : null,
                      icon: const Icon(Icons.skip_previous),
                    ),
                    IconButton(
                      iconSize: 44,
                      color: Colors.white,
                      tooltip:
                          ui.playing ? context.l10n.pause : context.l10n.play,
                      onPressed: () => ref
                          .read(playerControllerProvider.notifier)
                          .togglePlayPause(),
                      icon: Icon(
                        ui.playing ? Icons.pause_circle : Icons.play_circle,
                      ),
                    ),
                    IconButton(
                      iconSize: 32,
                      color: Colors.white,
                      tooltip: context.l10n.nextMedia,
                      onPressed: pl?.hasNext == true
                          ? () =>
                              ref.read(playerControllerProvider.notifier).next()
                          : null,
                      icon: const Icon(Icons.skip_next),
                    ),
                    IconButton(
                      iconSize: 28,
                      color: pl?.shuffle == true
                          ? Theme.of(context).colorScheme.primary
                          : Colors.white70,
                      tooltip: context.l10n.shuffle,
                      onPressed: () => ref
                          .read(playerControllerProvider.notifier)
                          .toggleShuffle(),
                      icon: const Icon(Icons.shuffle),
                    ),
                    IconButton(
                      iconSize: 28,
                      color: Colors.white,
                      tooltip: landscape
                          ? context.l10n.portrait
                          : context.l10n.landscape,
                      onPressed: () => unawaited(_toggleOrientation(context)),
                      icon: Icon(
                        landscape
                            ? Icons.stay_current_portrait
                            : Icons.stay_current_landscape,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _centerVideoControls() => VideoTransportRegion(
        child: ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: _video!,
          builder: (context, value, _) => VideoTransportControls(
            value: value,
            hasPrevious:
                ref.read(playerControllerProvider).playlist?.hasPrev == true,
            hasNext:
                ref.read(playerControllerProvider).playlist?.hasNext == true,
            onPrevious: () =>
                unawaited(ref.read(playerControllerProvider.notifier).prev()),
            onPlayPause: _toggleVideoPlayPause,
            onNext: () =>
                unawaited(ref.read(playerControllerProvider.notifier).next()),
          ),
        ),
      );

  Widget _videoBottomBar(PlayerUiState ui, bool landscape) {
    final video = _video;
    final playlist = ui.playlist;
    if (video == null || !video.value.isInitialized) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: Alignment.bottomCenter,
      child: ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: video,
        builder: (context, value, _) {
          return VideoBottomControls(
            key: ObjectKey(video),
            value: value,
            landscape: landscape,
            fitMode: _fitMode,
            hasPrevious: playlist?.hasPrev == true,
            hasNext: playlist?.hasNext == true,
            onPrevious: () =>
                unawaited(ref.read(playerControllerProvider.notifier).prev()),
            onSeek: _seekTo,
            onPlayPause: _toggleVideoPlayPause,
            onNext: () =>
                unawaited(ref.read(playerControllerProvider.notifier).next()),
            onToggleOrientation: () => unawaited(_toggleOrientation(context)),
            onChooseFit: () => unawaited(_chooseFit()),
            onOpenSettings: () => unawaited(_openSettings(ui)),
            showTransport: false,
            onOpenTracks: () => unawaited(openVideoAdvanced()),
            onPictureInPicture: videoPipSupported
                ? () => unawaited(enterVideoPictureInPicture())
                : null,
            onTrim: ref.read(videoTrimmerProvider).supported
                ? () => unawaited(_trim())
                : null,
            onPreviewFrameRequested: (position) =>
                videoPreviewFrame(video, position),
            onPreviewCancelled: () => clearVideoPreview(video),
            onSeekStarted: () => beginVideoSeek(video),
          );
        },
      ),
    );
  }
}
