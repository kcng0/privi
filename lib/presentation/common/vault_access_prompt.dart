import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/providers.dart';
import '../../core/l10n.dart';

/// True when vault files can be written. Otherwise explains [reason] and
/// offers the system settings; the user starts the action again afterwards.
Future<bool> ensureVaultAccess(
  BuildContext context,
  WidgetRef ref, {
  required String reason,
}) async {
  final access = ref.read(vaultAccessProvider);
  if (await access.isReady() || !access.requiresUserGrant) return true;
  if (!context.mounted) return false;
  final open = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(dialog.l10n.permissionNeeded),
      content: Text(reason),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(dialog.l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(dialog.l10n.openSettings),
        ),
      ],
    ),
  );
  if (open == true) await access.openSettings();
  return false;
}
