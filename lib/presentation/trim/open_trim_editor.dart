import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../application/gallery/gallery_controller.dart';
import '../../application/media/video_trim_controller.dart';
import '../../core/l10n.dart';
import '../common/vault_access_prompt.dart';
import '../visible/folder_cover_cache.dart';
import 'trim_page.dart';

/// Opens the editor and reports how the export ended. Null when nothing was
/// exported. Callers release their own player first.
Future<TrimResult?> openTrimEditor(
  BuildContext context,
  WidgetRef ref, {
  required TrimSource source,
  Duration initialPosition = Duration.zero,
}) async {
  final allowed = await ensureVaultAccess(
    context,
    ref,
    reason: context.l10n.trimPermissionBody,
  );
  if (!allowed || !context.mounted) return null;
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  final result = await Navigator.of(context).push<TrimResult>(
    MaterialPageRoute(
      builder: (_) =>
          TrimPage(source: source, initialPosition: initialPosition),
    ),
  );
  if (result == null) return null;
  final visible = source is VisibleTrimSource;
  if (visible) FolderCoverCache.clear();
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        switch (result.original) {
          TrimOriginalOutcome.kept => l10n.trimSaved(result.clipCount),
          TrimOriginalOutcome.replaced =>
            visible ? l10n.trimReplacedVisible : l10n.trimReplacedVault,
          TrimOriginalOutcome.couldNotRemove => l10n.trimOriginalNotRemoved,
        },
      ),
    ),
  );
  return result;
}

/// The real file behind a gallery video, or null when it has none.
Future<VisibleTrimSource?> visibleTrimSource(
  WidgetRef ref,
  String assetId,
) async {
  final sources =
      await ref.read(galleryServiceProvider).resolveForHide([assetId]);
  final source = sources.firstOrNull;
  if (source == null) return null;
  return VisibleTrimSource(
    assetId: assetId,
    path: source.path,
    name: p.basename(source.path),
    dateTaken: source.dateTaken,
  );
}
