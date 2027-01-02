# Project Agent Notes

## Root lock overlay invariant

- Trigger signal: auto-lock appears only after leaving a viewer/album route, or
  unlock resets the selected Visible/Invisible tab.
- Root cause: the lock screen is rendered inside the home route, or locking
  replaces and disposes `HomeShell` while another route remains above it.
- Correct approach: render authentication above the app Navigator, keep the app
  Navigator mounted, and disable its pointer, focus, and semantics while locked.
  An explicit Android PiP grant may display only its current video above this
  locked content. The grant is distinct from authentication: screen-off, PiP
  closure, or fullscreen return revokes it and pauses before revealing the lock
  overlay. A revoked PiP window stays black until fullscreen returns.
- Verification: cover a pushed private route with the lock overlay, unlock,
  confirm the route is retained, then pop it and confirm the selected tab is
  unchanged. Keep lifecycle and biometric regression tests passing.
- Scope: all lock transitions, including background resume, screen off/on,
  biometric prompts, VLC, and external picture viewers.

## Folder view preference invariant

- Trigger signal: sort, filter, or grid style resets after reopening a folder,
  or changing one folder unexpectedly changes another folder.
- Root cause: folder UI state is kept only in a screen State object or stored in
  global `AppSettings` without a source/folder namespace.
- Correct approach: use `MediaViewScope` for Visible folders and Invisible
  albums. Keep ordered sort criteria immutable; selection order is priority.
- Verification: recreate the provider container and confirm restoration, verify
  same-id Visible/Invisible scopes remain isolated, and exercise the sort-mode
  toggle and localized filter widgets.
- Scope: folder sort mode/criteria, rating/Hearts filters, and media-grid columns.
  Search remains ephemeral; home, playback, and security settings stay global.

## External playlist completion invariant

- Trigger signal: VLC Back advances the playlist, or a naturally completed
  external video returns to Privi without opening the next item.
- Root cause: an Android Activity Result only proves that the external player
  returned. VLC reports the same result code for Back and completion, and some
  versions reset their returned position/duration to 0/0 at natural end.
- Correct approach: normalize the tracked Activity Result into a one-shot
  `completed`/`interrupted` outcome. Advance only an active playlist hand-off;
  Back and unknown external-player results must remain on the current item.
- Verification: cover near-end VLC metadata, VLC's reset-at-end 0/0 result,
  quick Back, missing metadata, unrelated external viewers, lock bypass, and
  the player screen's system Back behavior.
- Scope: Android external video playlist playback. iOS continues to use the
  built-in player until it gains an explicit external hand-off contract.

## In-app video interaction and display invariant

- Trigger signal: Best fit stretches/crops a portrait video, a seek gesture
  flips the Viewer page, changing media overrides the chosen direction, or
  leaving playback keeps the app orientation locked.
- Root cause: route navigation, PageView gestures, video gestures, and system
  UI lifecycle are handled by overlapping widgets without one owner.
- Correct approach: video owns horizontal drag/double-tap seeking and
  left/right vertical brightness/volume swipes; dedicated bottom buttons own
  Previous/Next. Video Back exits after any open panel is dismissed. Default
  orientation follows the sensor; a session direction/axis lock survives media
  changes. Heart rating lives in settings. Route disposal restores system UI,
  brightness, and the previous orientation request. One viewport owns scaling:
  Best fit contains, Fit screen covers, Fill stretches, Original uses physical
  video pixels converted to logical pixels. Correct rotation/SAR exactly once.
- Verification: cover delayed native dimensions (duration alone is not ready),
  portrait/landscape and rotated/SAR videos, all fit modes and pixel densities,
  narrow controls, persisted preferences, seeking, manual navigation, and
  absence of the Viewer delete action. Android media_kit already reports display
  dimensions; never invent a 16:9 initialized size or rotate those dimensions
  again.
- Scope: built-in video playback in playlist and Viewer routes on Android and
  iOS. External-player completion remains governed by the separate invariant.

## Built-in playlist controller lifecycle invariant

- Trigger signal: repeatedly pressing Previous/Next eventually leaves the
  built-in playlist player on a permanent loading or black screen.
- Root cause: current-video synchronization and next-video preloading run as
  overlapping async tasks, allowing stale controllers to overwrite newer state
  or remain undisposed until Android exhausts decoder/surface resources.
- Correct approach: serialize all playlist video-controller operations, use
  latest-request identity checks after every async boundary, and dispose every
  stale or failed controller. Keep at most the current and one preloaded
  controller alive; render a controller only when its media id matches the
  playlist cursor, and expose initialization failures with Retry.
  The Android bridge must return a disposable id even when opening fails, then
  report failure on `videoEventsFor`; throwing from `createWithOptions` leaves
  video_player's creation barrier incomplete and can hang `dispose()`.
- Verification: hold the first controller in initialization, press Next
  repeatedly in ordered and shuffle modes, and confirm no second controller is
  created until the first operation settles. Confirm stale work is released,
  live controllers never exceed current plus preload, and failures do not
  remain as an indefinite spinner.
- Scope: built-in playlist video playback and preloading on Android and iOS.

## Lossless trim invariant

- Trigger signal: a failed, cancelled or interrupted trim loses or changes the
  original, leaves a partial video behind, or exports without one of its tracks.
- Root cause: the original is touched before every clip is verified and
  published, or a caller writes, publishes or deletes outside the export owner.
- Correct approach: `VideoTrimController` alone owns stage, verify, publish and
  original handling, in that order. Staged files live in `.trim` under a
  non-media extension. Unsupported tracks are refused, never dropped; Android
  hides some of them (Dolby sound in MKV), so compare its count with the
  player's. Kept ranges start on keyframes. Seek only through `syncAtOrBefore`
  and `syncAfter`: seeking to a keyframe's own reported time lands on the
  keyframe before it. Sample times can be negative behind an edit list, so test
  for the end with `atEnd`, never with a negative time. A screen disposes its player through its own serialized
  path before opening the editor, and creates it again on return.
- Verification: fail and cancel each export step and confirm the original row
  and file are unchanged and no clip remains; decline the Android delete prompt
  and confirm both videos stay; run the emulator trim cases after any change to
  the extractor or muxer code.
- Scope: Android 11+ trimming from Visible, Invisible and every player route.
