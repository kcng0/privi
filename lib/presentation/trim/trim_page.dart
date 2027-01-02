import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../application/lock/lock_controller.dart';
import '../../application/media/trim_editor_controller.dart';
import '../../application/media/video_trim_controller.dart';
import '../../application/platform/video_trimmer.dart';
import '../../application/player/advanced_video_controller.dart';
import '../../application/player/picture_in_picture_controller.dart';
import '../../application/providers.dart';
import '../../application/settings/settings_controller.dart';
import '../../core/constants.dart';
import '../../core/l10n.dart';
import '../../core/theme/vault_colors.dart';
import '../../data/services/playback/vault_video_player.dart';
import '../../data/services/video_frame_service.dart';
import '../../domain/enums.dart';
import '../../domain/models/trim_edit.dart';
import '../common/keep_vault_unlocked.dart';
import '../player/video_playback_lifecycle.dart';
import '../player/video_player_surface.dart';
import 'trim_export_sheet.dart';
import 'trim_format.dart';
import 'trim_timeline.dart';

/// Lossless trimming editor. Pops a [TrimResult] after a finished export.
class TrimPage extends ConsumerStatefulWidget {
  const TrimPage({
    super.key,
    required this.source,
    this.initialPosition = Duration.zero,
  });

  final TrimSource source;
  final Duration initialPosition;

  @override
  ConsumerState<TrimPage> createState() => _TrimPageState();
}

class _TrimPageState extends ConsumerState<TrimPage> {
  static const _step = Duration(milliseconds: 100);

  /// Stop just before the end: an ended input cannot show a seek target.
  static const _endMargin = Duration(milliseconds: 200);

  late final PictureInPictureController _playback;
  late final VideoTrimmer _trimmer;
  final _playhead = ValueNotifier(Duration.zero);

  TrimSourceInfo? _info;
  TrimEditorController? _editor;
  VaultVideoPlayerController? _video;
  AdvancedVideoController? _advanced;
  TrimSourceStatus? _problem;

  late final AppLifecycleListener _lifecycle;
  Duration? _pendingSeek;
  bool _seeking = false;

  /// Whether the player has drawn a frame. Locking the vault or leaving the app
  /// can stop the first play.
  bool _hasPicture = false;
  Duration? _stopAt;
  bool _leaving = false;

  String get _mediaId => 'trim:${widget.source.path}';

  @override
  void initState() {
    super.initState();
    _playback = ref.read(pictureInPictureControllerProvider.notifier);
    _trimmer = ref.read(videoTrimmerProvider);
    _lifecycle = AppLifecycleListener(onResume: _ensurePicture);
    unawaited(_load());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _advanced?.dispose();
    _editor?.dispose();
    final video = _video;
    _video = null;
    if (video != null) {
      video.removeListener(_onVideoTick);
      _playback.releaseController(video);
      unawaited(video.dispose());
    }
    unawaited(_trimmer.closeSource().catchError((Object _) {}));
    _playhead.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final path = widget.source.path;
    VaultVideoPlayerController? video;
    try {
      final info = await _trimmer.inspect(path);
      if (!mounted) return;
      if (info.status != TrimSourceStatus.supported) {
        setState(() => _problem = info.status);
        return;
      }
      video = VaultVideoPlayerController.file(
        File(path),
        videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: true),
      );
      await video.initialize();
      if (!mounted) return;
      if (!_sameVideo(info, video.value)) {
        setState(() => _problem = TrimSourceStatus.unsupportedVideo);
        return;
      }
      final editor = TrimEditorController(
        trimmer: _trimmer,
        path: path,
        duration: info.duration,
      )..addListener(_onEdited);
      final advanced = AdvancedVideoController(video)
        ..addListener(_checkAudioTracks);
      video.addListener(_onVideoTick);
      setState(() {
        _info = info;
        _editor = editor;
        _advanced = advanced;
        _video = video;
      });
      _checkAudioTracks();
      _seek(_clamp(widget.initialPosition));
    } catch (error, stackTrace) {
      debugPrint('open trim editor: $error\n$stackTrace');
      if (mounted) setState(() => _problem = TrimSourceStatus.unreadable);
    } finally {
      if (video != null && !identical(video, _video)) {
        await video.dispose();
      }
    }
  }

  /// Cuts are placed on the player's timeline and judged by its picture. When
  /// the platform reads another length or shape from the same file, a copy
  /// would not match what the user saw.
  static bool _sameVideo(TrimSourceInfo info, VideoPlayerValue video) {
    final aspect = info.aspectRatio;
    return (info.duration - video.duration).abs() <=
            const Duration(seconds: 1) &&
        (aspect == null || (video.aspectRatio / aspect - 1).abs() <= 0.02);
  }

  /// The platform extractor can miss a track that the player can play. Never
  /// write a clip that silently lost sound.
  void _checkAudioTracks() {
    final info = _info;
    final advanced = _advanced;
    if (!mounted || info == null || advanced == null) return;
    if (_realTracks(advanced.value.audioTracks) > info.audioTracks &&
        _problem == null) {
      _pause();
      setState(() => _problem = TrimSourceStatus.unsupportedAudio);
    }
  }

  /// LibVLC lists "off" as track -1.
  static int _realTracks(List<AdvancedVideoTrack> tracks) =>
      tracks.where((track) => track.id != '-1').length;

  void _onEdited() {
    if (mounted) setState(() {});
  }

  Duration _clamp(Duration position) {
    final last = (_info?.duration ?? Duration.zero) - _endMargin;
    if (position > last) position = last;
    return position.isNegative ? Duration.zero : position;
  }

  void _onVideoTick() {
    final video = _video;
    if (video == null || !video.value.isPlaying || _seeking) return;
    _hasPicture = true;
    final position = video.value.position;
    final stop = _stopAt ?? _info!.duration;
    if (position >= stop - (_stopAt == null ? _endMargin : Duration.zero)) {
      _pause();
      _playhead.value = _stopAt ?? _clamp(position);
      _stopAt = null;
      return;
    }
    _playhead.value = position;
  }

  void _pause() {
    final video = _video;
    if (video != null && video.value.isPlaying) unawaited(video.pause());
  }

  Future<void> _togglePlay() async {
    final video = _video;
    if (video == null) return;
    _stopAt = null;
    if (video.value.isPlaying) return video.pause();
    if (_playhead.value >= _clamp(_info!.duration)) {
      _playhead.value = Duration.zero;
    }
    await _playFrom(_playhead.value);
  }

  Future<void> _playSegment() async {
    final segment = _editor?.edit.selectedSegment;
    if (segment == null) return;
    _stopAt = null;
    _playhead.value = segment.start;
    await _playFrom(segment.start);
    _stopAt = segment.end;
  }

  Future<void> _playFrom(Duration position) async {
    final video = _video;
    if (video == null) return;
    await video.seekTo(_playerTime(position));
    if (!mounted || !identical(video, _video)) return;
    await _playback.playIfAllowed(controller: video, mediaId: _mediaId);
  }

  /// The player counts milliseconds. Rounding a keyframe down would show the
  /// frame before it.
  static Duration _playerTime(Duration position) =>
      Duration(milliseconds: (position.inMicroseconds / 1000).ceil());

  void _ensurePicture() {
    if (_video != null && !_hasPicture) _seek(_playhead.value);
  }

  void _seek(Duration position) {
    _stopAt = null;
    _playhead.value = position;
    _pendingSeek = position;
    if (!_seeking) unawaited(_drainSeeks());
  }

  /// Only the newest target matters while a finger is moving.
  Future<void> _drainSeeks() async {
    _seeking = true;
    try {
      while (_pendingSeek != null) {
        final target = _pendingSeek!;
        _pendingSeek = null;
        final video = _video;
        if (video == null) return;
        if (!_hasPicture || video.value.isCompleted) {
          _hasPicture = await _startPicture(video, target);
          if (!identical(video, _video)) return;
        }
        // A newer target makes this one pointless.
        if (_pendingSeek == null) await video.seekTo(_playerTime(target));
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
    } catch (error) {
      debugPrint('trim seek: $error');
    } finally {
      _seeking = false;
    }
  }

  /// A paused seek only updates a picture that exists. Play silently near the
  /// target until the first frame, far enough from the end not to reach it.
  /// False when something else stopped the player before that.
  Future<bool> _startPicture(
    VaultVideoPlayerController video,
    Duration target,
  ) async {
    final latest = _info!.duration - const Duration(seconds: 2);
    final from = target < latest ? target : latest;
    final time = _playerTime(from.isNegative ? Duration.zero : from);
    await video.setVolume(0);
    try {
      await video.seekTo(time);
      final played =
          await _playback.playIfAllowed(controller: video, mediaId: _mediaId);
      for (var wait = 0; played && wait < 30; wait++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        if (!identical(video, _video)) return false;
        if (video.value.position > time || !video.value.isPlaying) break;
      }
      final shown =
          played && (video.value.position > time || video.value.isPlaying);
      await video.pause();
      return shown;
    } finally {
      if (identical(video, _video)) await video.setVolume(1);
    }
  }

  Future<Duration> _position() async {
    final video = _video;
    if (video == null || !video.value.isPlaying) return _playhead.value;
    return await video.position ?? _playhead.value;
  }

  Future<void> _edit(
    Future<bool> Function(TrimEditorController editor) change, {
    Duration Function(TrimEdit edit)? moveTo,
  }) async {
    final editor = _editor;
    if (editor == null) return;
    bool done;
    try {
      done = await change(editor);
    } catch (error) {
      debugPrint('trim edit: $error');
      done = false;
    }
    if (!mounted) return;
    if (!done) {
      unawaited(HapticFeedback.lightImpact());
      _show(context.l10n.trimDoesNotFit);
      return;
    }
    // Show the real cut, which can sit on a nearby keyframe.
    if (moveTo != null && _video?.value.isPlaying != true) {
      _seek(_clamp(moveTo(editor.edit)));
    }
  }

  Future<void> _setStart() async {
    final position = await _position();
    await _edit(
      (editor) => editor.setStart(position),
      moveTo: (edit) => edit.selectedSegment!.start,
    );
  }

  Future<void> _setEnd() async {
    final position = await _position();
    await _edit((editor) => editor.setEnd(position));
  }

  Future<void> _add() async {
    final position = await _position();
    await _edit(
      (editor) => editor.add(position),
      moveTo: (edit) => edit.selectedSegment!.start,
    );
  }

  Future<void> _split() async {
    final position = await _position();
    await _edit(
      (editor) => editor.split(position),
      moveTo: (edit) => edit.selectedSegment!.start,
    );
  }

  Future<void> _toKeyframe({required bool next}) async {
    final editor = _editor;
    if (editor == null) return;
    _pause();
    final around = await editor.keyframesAround(await _position());
    final target = next ? around.next : around.previous;
    if (mounted && target != null) _seek(target);
  }

  void _show(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _export() async {
    final info = _info;
    final edit = _editor?.edit;
    if (info == null || edit == null || !edit.hasChanges) return;
    _stopAt = null;
    _pause();
    final l10n = context.l10n;
    final choice = await showTrimExportSheet(
      context,
      edit: edit,
      sourceBytes: info.sizeBytes,
      dropsSubtitles: _realTracks(_advanced!.value.subtitleTracks) > 0,
      replaceBody: switch (widget.source) {
        VaultTrimSource() => l10n.trimReplaceVaultBody(
            ref.read(settingsControllerProvider).recycleRetentionDays,
          ),
        VisibleTrimSource() => l10n.trimReplaceVisibleBody,
      },
    );
    if (choice == null || !mounted) return;

    final cancellation = TrimCancellation();
    final progress = ValueNotifier<double?>(0);
    final navigator = Navigator.of(context);
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _ExportProgressDialog(
          progress: progress,
          onCancel: cancellation.cancel,
        ),
      ),
    );
    TrimResult? result;
    TrimFailure? failure;
    try {
      result = await ref.read(videoTrimControllerProvider).export(
            source: widget.source,
            info: info,
            edit: edit,
            separateFiles: choice.separateFiles,
            replaceOriginal: choice.replaceOriginal,
            cancellation: cancellation,
            onProgress: (fraction) {
              if (progress.value != null) progress.value = fraction;
            },
            onPublishing: () => progress.value = null,
          );
    } on TrimException catch (error) {
      debugPrint('$error');
      failure = error.failure;
    } catch (error, stackTrace) {
      debugPrint('trim export: $error\n$stackTrace');
      failure = TrimFailure.failed;
    }
    if (!mounted) return;
    navigator.pop();
    if (result != null) {
      setState(() => _leaving = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) navigator.pop(result);
      });
      return;
    }
    _show(
      switch (failure!) {
        TrimFailure.cancelled => l10n.cancelled,
        TrimFailure.noSpace => l10n.trimNoSpace,
        TrimFailure.tooLarge => l10n.trimTooLarge,
        TrimFailure.needStorageAccess => l10n.trimPermissionBody,
        TrimFailure.failed => l10n.trimFailed,
      },
    );
  }

  Future<void> _confirmDiscard() async {
    _pause();
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(dialog.l10n.trimDiscardTitle),
        content: Text(dialog.l10n.trimDiscardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(dialog.l10n.trimKeepEditing),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(dialog.l10n.discardChanges),
          ),
        ],
      ),
    );
    if (discard != true || !mounted) return;
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(lockControllerProvider, (_, lock) {
      if (lock.status == LockStatus.unlocked) _ensurePicture();
    });
    final editor = _editor;
    final ready = _problem == null && editor != null;
    return KeepVaultUnlocked(
      child: PopScope(
        canPop: _leaving || !ready || !editor.canUndo,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_confirmDiscard());
        },
        child: Scaffold(
          backgroundColor: context.vaultColors.surface,
          appBar: AppBar(
            backgroundColor: context.vaultColors.chrome,
            title: Text(
              widget.source.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16),
            ),
            actions: [
              if (ready) ...[
                IconButton(
                  tooltip: context.l10n.trimUndo,
                  icon: const Icon(Icons.undo),
                  onPressed: editor.canUndo ? editor.undo : null,
                ),
                IconButton(
                  tooltip: context.l10n.trimRedo,
                  icon: const Icon(Icons.redo),
                  onPressed: editor.canRedo ? editor.redo : null,
                ),
                TextButton(
                  key: const Key('trim-export'),
                  onPressed: editor.edit.hasChanges ? _export : null,
                  child: Text(context.l10n.trimExport),
                ),
              ],
            ],
          ),
          body: switch (_problem) {
            final problem? => _ProblemView(problem),
            null when !ready =>
              const Center(child: CircularProgressIndicator()),
            null => SafeArea(child: _editorBody(editor!)),
          },
        ),
      ),
    );
  }

  Widget _editorBody(TrimEditorController editor) {
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _times(editor.edit),
        _transport(editor.edit),
        Padding(
          // Clear of the edges, where Android reads a drag as Back.
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TrimTimeline(
            edit: editor.edit,
            position: _playhead,
            loadFrame: (position) => VideoFrameService().frameAtTime(
              path: widget.source.path,
              position: position,
              maxSize: 128,
            ),
            loadKeyframes: (window, {required limit}) =>
                _trimmer.keyframesIn(widget.source.path, window, limit: limit),
            onScrub: (position) => _seek(_clamp(position)),
            onSelect: editor.select,
            onEdge: (position, {required start}) => unawaited(
              _edit(
                (editor) =>
                    start ? editor.setStart(position) : editor.setEnd(position),
                moveTo: (edit) => start
                    ? edit.selectedSegment!.start
                    : edit.selectedSegment!.end,
              ),
            ),
          ),
        ),
        _segments(editor),
        _actions(editor),
      ],
    );
    if (!landscape) {
      return Column(children: [Expanded(child: _picture()), controls]);
    }
    return Row(
      children: [
        Expanded(flex: 2, child: _picture()),
        Expanded(flex: 3, child: SingleChildScrollView(child: controls)),
      ],
    );
  }

  Widget _picture() => ColoredBox(
        color: Colors.black,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => unawaited(_togglePlay()),
          child: VideoPlaybackLifecycle(
            controller: _video!,
            mediaId: _mediaId,
            child: ValueListenableBuilder<AdvancedVideoState>(
              valueListenable: _advanced!,
              builder: (_, state, __) => VideoViewport(
                controller: _video!,
                fitMode: VideoFitMode.fit,
                displaySize:
                    state.displaySize.isEmpty ? null : state.displaySize,
              ),
            ),
          ),
        ),
      );

  Widget _times(TrimEdit edit) => Padding(
        padding: const EdgeInsets.fromLTRB(20, AppSpacing.sm, 20, 0),
        child: DefaultTextStyle.merge(
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
          child: Row(
            children: [
              ValueListenableBuilder(
                valueListenable: _playhead,
                builder: (_, position, __) => Text(
                  '${formatTrimTime(position)} / '
                  '${formatTrimTime(edit.duration)}',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  context.l10n.trimResultLength(
                    formatTrimTime(edit.keptLength),
                  ),
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _transport(TrimEdit edit) {
    final l10n = context.l10n;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        IconButton(
          tooltip: l10n.trimPreviousKeyframe,
          icon: const Icon(Icons.keyboard_double_arrow_left),
          onPressed: () => unawaited(_toKeyframe(next: false)),
        ),
        IconButton(
          tooltip: l10n.trimStepBack,
          icon: const Icon(Icons.chevron_left),
          onPressed: () => _seek(_clamp(_playhead.value - _step)),
        ),
        ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: _video!,
          builder: (_, value, __) => IconButton(
            tooltip: value.isPlaying ? l10n.pause : l10n.play,
            iconSize: 40,
            icon: Icon(
              value.isPlaying
                  ? Icons.pause_circle_filled
                  : Icons.play_circle_filled,
            ),
            onPressed: () => unawaited(_togglePlay()),
          ),
        ),
        IconButton(
          tooltip: l10n.trimStepForward,
          icon: const Icon(Icons.chevron_right),
          onPressed: () => _seek(_clamp(_playhead.value + _step)),
        ),
        IconButton(
          tooltip: l10n.trimNextKeyframe,
          icon: const Icon(Icons.keyboard_double_arrow_right),
          onPressed: () => unawaited(_toKeyframe(next: true)),
        ),
        IconButton(
          tooltip: l10n.trimPlaySegment,
          icon: const Icon(Icons.slideshow),
          onPressed:
              edit.selected == null ? null : () => unawaited(_playSegment()),
        ),
      ],
    );
  }

  Widget _segments(TrimEditorController editor) {
    final edit = editor.edit;
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: edit.segments.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (_, index) {
          final segment = edit.segments[index];
          return ChoiceChip(
            key: ValueKey('trim-segment-$index'),
            showCheckmark: false,
            selected: index == edit.selected,
            label: Text(
              '${index + 1}  ${formatTrimTime(segment.start)} – '
              '${formatTrimTime(segment.end)}',
              style: const TextStyle(
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            onSelected: (_) {
              editor.select(index);
              _seek(_clamp(segment.start));
            },
          );
        },
      ),
    );
  }

  Widget _actions(TrimEditorController editor) {
    final l10n = context.l10n;
    final hasSelection = editor.edit.selected != null;
    final removing = editor.edit.mode == TrimMode.remove;
    final error = Theme.of(context).colorScheme.error;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Action(
            icon: Icons.first_page,
            label: l10n.trimSetStart,
            onTap: hasSelection ? () => unawaited(_setStart()) : null,
          ),
          _Action(
            icon: Icons.last_page,
            label: l10n.trimSetEnd,
            onTap: hasSelection ? () => unawaited(_setEnd()) : null,
          ),
          _Action(
            icon: Icons.vertical_split_outlined,
            label: l10n.trimSplit,
            onTap: () => unawaited(_split()),
          ),
          _Action(
            icon: Icons.add,
            label: l10n.trimAddSegment,
            onTap: () => unawaited(_add()),
          ),
          _Action(
            icon: Icons.delete_outline,
            label: l10n.trimDeleteSegment,
            onTap: hasSelection
                ? () => unawaited(_edit((editor) => editor.removeSelected()))
                : null,
          ),
          _Action(
            icon: Icons.contrast,
            label: removing ? l10n.trimModeRemove : l10n.trimModeKeep,
            color: removing ? error : null,
            onTap: () => unawaited(_edit((editor) => editor.toggleMode())),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final shade = onTap == null ? Colors.white24 : color ?? Colors.white;
    // Equal shares keep every action on screen, whatever the language.
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: shade, size: 24),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(color: shade, fontSize: 12, height: 1.2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProblemView extends StatelessWidget {
  const _ProblemView(this.problem);

  final TrimSourceStatus problem;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(
            switch (problem) {
              TrimSourceStatus.unsupportedAudio =>
                context.l10n.trimUnsupportedAudio,
              TrimSourceStatus.unsupportedVideo =>
                context.l10n.trimUnsupportedVideo,
              _ => context.l10n.trimUnreadable,
            },
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
        ),
      );
}

/// [progress] is null once the work can no longer be cancelled.
class _ExportProgressDialog extends StatefulWidget {
  const _ExportProgressDialog({required this.progress, required this.onCancel});

  final ValueNotifier<double?> progress;
  final VoidCallback onCancel;

  @override
  State<_ExportProgressDialog> createState() => _ExportProgressDialogState();
}

class _ExportProgressDialogState extends State<_ExportProgressDialog> {
  bool _cancelling = false;

  void _cancel() {
    if (_cancelling || widget.progress.value == null) return;
    setState(() => _cancelling = true);
    widget.onCancel();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (_, __) => _cancel(),
        child: ValueListenableBuilder(
          valueListenable: widget.progress,
          builder: (context, progress, _) => AlertDialog(
            title: Text(
              progress == null
                  ? context.l10n.trimSaving
                  : context.l10n.trimExporting,
            ),
            content: LinearProgressIndicator(value: progress),
            actions: [
              TextButton(
                onPressed: progress == null || _cancelling ? null : _cancel,
                child: Text(context.l10n.cancel),
              ),
            ],
          ),
        ),
      );
}
