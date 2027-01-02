/// Puts trimmed clips into the phone's own gallery.
abstract interface class VisibleClipLibrary {
  /// Moves [stagedPath] to [destination] without replacing an existing file,
  /// and waits until the gallery lists it. False leaves no file behind at
  /// [destination]; the staged file may remain.
  Future<bool> publish({
    required String stagedPath,
    required String destination,
    required String mimeType,
    DateTime? dateTaken,
  });

  /// Takes back a clip that [publish] moved.
  Future<void> withdraw(String path);

  /// Deletes a gallery video. False when the user declined the system prompt.
  Future<bool> deleteOriginal(String assetId);
}
