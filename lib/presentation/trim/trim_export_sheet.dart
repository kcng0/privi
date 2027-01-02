import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../core/l10n.dart';
import '../../domain/models/trim_edit.dart';
import '../common/vault_sheet.dart';
import 'trim_format.dart';

@immutable
class TrimExportChoice {
  const TrimExportChoice({
    required this.separateFiles,
    required this.replaceOriginal,
  });

  final bool separateFiles;
  final bool replaceOriginal;
}

/// Asks how to save. Null when dismissed.
Future<TrimExportChoice?> showTrimExportSheet(
  BuildContext context, {
  required TrimEdit edit,
  required int sourceBytes,
  required bool dropsSubtitles,
  required String replaceBody,
}) =>
    showVaultSheet<TrimExportChoice>(
      context,
      isScrollControlled: true,
      builder: (_) => _TrimExportSheet(
        edit: edit,
        sourceBytes: sourceBytes,
        dropsSubtitles: dropsSubtitles,
        replaceBody: replaceBody,
      ),
    );

class _TrimExportSheet extends StatefulWidget {
  const _TrimExportSheet({
    required this.edit,
    required this.sourceBytes,
    required this.dropsSubtitles,
    required this.replaceBody,
  });

  final TrimEdit edit;
  final int sourceBytes;
  final bool dropsSubtitles;
  final String replaceBody;

  @override
  State<_TrimExportSheet> createState() => _TrimExportSheetState();
}

class _TrimExportSheetState extends State<_TrimExportSheet> {
  bool _separate = false;
  bool _replace = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final edit = widget.edit;
    final parts = edit.keptRanges.length;
    final bytes = widget.sourceBytes *
        edit.keptLength.inMicroseconds ~/
        edit.duration.inMicroseconds;
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (parts > 1) ...[
              RadioGroup<bool>(
                groupValue: _separate,
                onChanged: (value) => setState(() => _separate = value!),
                child: Column(
                  children: [
                    RadioListTile(
                      value: false,
                      title: Text(l10n.trimOutputMerge),
                    ),
                    RadioListTile(
                      value: true,
                      title: Text(l10n.trimOutputSeparate(parts)),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
            ],
            RadioGroup<bool>(
              groupValue: _replace,
              onChanged: (value) => setState(() => _replace = value!),
              child: Column(
                children: [
                  RadioListTile(
                    value: false,
                    title: Text(l10n.trimSaveAsNew),
                    subtitle: Text(l10n.trimSaveAsNewBody),
                  ),
                  RadioListTile(
                    value: true,
                    title: Text(l10n.trimReplaceOriginal),
                    subtitle: Text(widget.replaceBody),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.trimEstimate(
                      formatTrimTime(edit.keptLength),
                      formatTrimSize(bytes),
                    ),
                    style: const TextStyle(color: Colors.white70),
                  ),
                  if (widget.dropsSubtitles)
                    Text(
                      l10n.trimSubtitlesDropped,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    key: const Key('trim-export-confirm'),
                    onPressed: () => Navigator.pop(
                      context,
                      TrimExportChoice(
                        separateFiles: _separate,
                        replaceOriginal: _replace,
                      ),
                    ),
                    child: Text(l10n.trimExport),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
