import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privi/application/backup/vault_backup_controller.dart';
import 'package:privi/application/lock/lock_controller.dart';
import 'package:privi/application/platform/vault_access.dart';
import 'package:privi/application/providers.dart';
import 'package:privi/application/update/app_restart_service.dart';
import 'package:privi/application/update/app_update_service.dart';
import 'package:privi/application/update/external_url_launcher.dart';
import 'package:privi/core/app_build_info.dart';
import 'package:privi/core/constants.dart';
import 'package:privi/data/services/vault_backup_service.dart';
import 'package:privi/domain/enums.dart';
import 'package:privi/l10n/app_localizations.dart';
import 'package:privi/presentation/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('About reads the package version and build number',
      (tester) async {
    await _pumpSettings(tester, _FakeAppUpdateService());
    await tester.scrollUntilVisible(find.text(AppInfo.name), 500);

    expect(find.text('v1.2.3 (42) · Patch 7 · MIT License'), findsOneWidget);

    await tester.tap(find.widgetWithText(ListTile, AppInfo.name));
    await tester.pumpAndSettle();

    expect(find.text('Version 1.2.3 (42) · Patch 7'), findsOneWidget);
  });

  testWidgets('update is not downloaded before user confirmation',
      (tester) async {
    final service = _FakeAppUpdateService(
      status: AppUpdateStatus.hotUpdateAvailable,
    );
    final restart = _FakeAppRestartService();
    await _pumpSettings(tester, service, appRestartService: restart);
    await tester.scrollUntilVisible(find.text('Check updates'), 500);

    await tester.tap(find.text('Check updates'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(service.checkCalls, 1);
    expect(service.downloadCalls, 0);
    expect(find.text('Update available'), findsOneWidget);
    expect(find.text('Download and restart now?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Later'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(service.downloadCalls, 0);
    expect(restart.restartCalls, 0);
  });

  testWidgets('confirmed update downloads and restarts the app',
      (tester) async {
    final service = _FakeAppUpdateService(
      status: AppUpdateStatus.hotUpdateAvailable,
    );
    final restart = _FakeAppRestartService();
    await _pumpSettings(tester, service, appRestartService: restart);
    await tester.scrollUntilVisible(find.text('Check updates'), 500);

    await tester.tap(find.text('Check updates'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.widgetWithText(FilledButton, 'Update'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(service.downloadCalls, 1);
    expect(restart.restartCalls, 1);
    expect(find.text('Restart failed. Reopen Privi.'), findsNothing);
  });

  testWidgets('manual-relaunch platforms never request an automatic restart',
      (tester) async {
    final service = _FakeAppUpdateService(
      status: AppUpdateStatus.hotUpdateAvailable,
    );
    final restart = _FakeAppRestartService(
      automaticRestartSupported: false,
    );
    await _pumpSettings(tester, service, appRestartService: restart);
    await tester.scrollUntilVisible(find.text('Check updates'), 500);

    await tester.tap(find.text('Check updates'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.text('Download now? Reopen Privi to apply it.'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Update'));
    await tester.pumpAndSettle();

    expect(service.downloadCalls, 1);
    expect(restart.restartCalls, 0);
    expect(
      find.text('Update downloaded. Reopen Privi to apply it.'),
      findsOneWidget,
    );
  });

  testWidgets('ready update restarts without downloading again',
      (tester) async {
    final service = _FakeAppUpdateService(
      status: AppUpdateStatus.restartRequired,
    );
    final restart = _FakeAppRestartService();
    await _pumpSettings(tester, service, appRestartService: restart);
    await tester.scrollUntilVisible(find.text('Check updates'), 500);

    await tester.tap(find.text('Check updates'));
    await tester.pumpAndSettle();

    expect(service.downloadCalls, 0);
    expect(restart.restartCalls, 1);
  });

  testWidgets('up-to-date check does not request download permission',
      (tester) async {
    final service = _FakeAppUpdateService();
    await _pumpSettings(tester, service);
    await tester.scrollUntilVisible(find.text('Check updates'), 500);

    await tester.tap(find.text('Check updates'));
    await tester.pumpAndSettle();

    expect(service.downloadCalls, 0);
    expect(find.text('Update available'), findsNothing);
    expect(find.text('Up to date'), findsOneWidget);
  });

  testWidgets('download failure remains visible', (tester) async {
    final service = _FakeAppUpdateService(
      status: AppUpdateStatus.hotUpdateAvailable,
      downloadError: Exception('network unavailable'),
    );
    final restart = _FakeAppRestartService();
    await _pumpSettings(tester, service, appRestartService: restart);
    await tester.scrollUntilVisible(find.text('Check updates'), 500);

    await tester.tap(find.text('Check updates'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.widgetWithText(FilledButton, 'Update'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(service.downloadCalls, 1);
    expect(restart.restartCalls, 0);
    expect(find.text('Update failed'), findsOneWidget);
  });

  testWidgets('restart failure remains visible after a successful download',
      (tester) async {
    final service = _FakeAppUpdateService(
      status: AppUpdateStatus.hotUpdateAvailable,
    );
    final restart = _FakeAppRestartService(
      error: StateError('restart unavailable'),
    );
    await _pumpSettings(tester, service, appRestartService: restart);
    await tester.scrollUntilVisible(find.text('Check updates'), 500);

    await tester.tap(find.text('Check updates'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.widgetWithText(FilledButton, 'Update'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(service.downloadCalls, 1);
    expect(restart.restartCalls, 1);
    expect(find.text('Restart failed. Reopen Privi.'), findsOneWidget);
  });

  testWidgets('GitHub release requires confirmation before opening its page',
      (tester) async {
    final releaseUri = Uri.parse(
      'https://github.com/kcng0/privi/releases/tag/v1.2.4',
    );
    final service = _FakeAppUpdateService(
      result: AppUpdateCheck.appReleaseAvailable(
        version: '1.2.4',
        uri: releaseUri,
      ),
    );
    final launcher = _FakeExternalUrlLauncher();
    await _pumpSettings(tester, service, externalUrlLauncher: launcher);
    await tester.scrollUntilVisible(find.text('Check updates'), 500);

    await tester.tap(find.text('Check updates'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Privi 1.2.4 is available on GitHub.'), findsOneWidget);
    expect(launcher.openedUris, isEmpty);

    await tester.tap(find.widgetWithText(FilledButton, 'View'));
    await tester.pumpAndSettle();

    expect(launcher.openedUris, [releaseUri]);
    expect(service.downloadCalls, 0);
  });

  testWidgets('backup entries are disabled while one workflow is active',
      (tester) async {
    await _pumpSettings(
      tester,
      _FakeAppUpdateService(),
      backupBusy: true,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('settings-export-vault')),
      500,
    );

    final exportTile = tester.widget<ListTile>(
      find.byKey(const ValueKey('settings-export-vault')),
    );
    final restoreTile = tester.widget<ListTile>(
      find.byKey(const ValueKey('settings-restore-vault')),
    );
    expect(exportTile.onTap, isNull);
    expect(restoreTile.onTap, isNull);
  });

  testWidgets('backup directory picker failure remains visible',
      (tester) async {
    await _pumpSettings(
      tester,
      _FakeAppUpdateService(),
      backupDirectoryPicker: (_) async {
        throw StateError('picker unavailable');
      },
    );
    final exportTile = find.byKey(const ValueKey('settings-export-vault'));
    await tester.scrollUntilVisible(exportTile, 500);

    await tester.tap(exportTile);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text("Couldn't open folders. Try again."), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('malformed backup identifies the failed item and stage',
      (tester) async {
    await _pumpSettings(
      tester,
      _FakeAppUpdateService(),
      backupDirectoryPicker: (_) async => '/backup',
      backupOperations: const _RestoreFailureOperations(
        VaultBackupException(
          VaultBackupErrorCode.malformedManifest,
          fileName: 'missing-album-id',
          stage: VaultBackupStage.checkingBackup,
        ),
      ),
    );
    final restoreTile = find.byKey(const ValueKey('settings-restore-vault'));
    await tester.scrollUntilVisible(restoreTile, 500);

    await tester.tap(restoreTile);
    await tester.pumpAndSettle();

    expect(find.text('Checking backup'), findsOneWidget);
    expect(
      find.text('Invalid manifest item: missing-album-id'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('vault-backup-retry')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('backup prompts for all-files access when grant is missing',
      (tester) async {
    final access = _FakeVaultAccess(ready: false, requiresUserGrant: true);
    var pickerCalls = 0;
    await _pumpSettings(
      tester,
      _FakeAppUpdateService(),
      vaultAccess: access,
      backupDirectoryPicker: (_) async {
        pickerCalls++;
        return '/backup';
      },
    );
    final restoreTile = find.byKey(const ValueKey('settings-restore-vault'));
    await tester.scrollUntilVisible(restoreTile, 500);

    await tester.tap(restoreTile);
    await tester.pumpAndSettle();

    expect(pickerCalls, 0);
    expect(find.text('Permission needed'), findsOneWidget);
    expect(
      find.text(
        'Privi needs all-files access to export or restore backups. '
        'Open Settings to allow it, then try again.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();

    expect(access.openSettingsCalls, 1);
  });
}

Future<void> _pumpSettings(
  WidgetTester tester,
  AppUpdateService appUpdateService, {
  AppRestartService? appRestartService,
  ExternalUrlLauncher? externalUrlLauncher,
  VaultAccess? vaultAccess,
  VaultBackupDirectoryPicker? backupDirectoryPicker,
  VaultBackupOperations? backupOperations,
  bool backupBusy = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        appBuildInfoProvider.overrideWithValue(
          AppBuildInfo(
            version: '1.2.3',
            buildNumber: '42',
            patchNumber: 7,
          ),
        ),
        appRestartServiceProvider.overrideWithValue(
          appRestartService ?? _FakeAppRestartService(),
        ),
        externalUrlLauncherProvider.overrideWithValue(
          externalUrlLauncher ?? _FakeExternalUrlLauncher(),
        ),
        appUpdateServiceProvider.overrideWithValue(appUpdateService),
        lockControllerProvider.overrideWith(_UnlockedLock.new),
        vaultAccessProvider.overrideWithValue(
          vaultAccess ?? _FakeVaultAccess(),
        ),
        vaultSizeBytesProvider.overrideWith((ref) async => 0),
        if (backupDirectoryPicker != null)
          vaultBackupDirectoryPickerProvider.overrideWithValue(
            backupDirectoryPicker,
          ),
        if (backupOperations != null)
          vaultBackupServiceProvider.overrideWithValue(backupOperations),
        if (backupBusy)
          vaultBackupControllerProvider.overrideWith(
            _BusyVaultBackupController.new,
          ),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _BusyVaultBackupController extends VaultBackupController {
  @override
  VaultBackupUiState build() => const VaultBackupUiState(
        operation: VaultBackupOperation.export,
        status: VaultBackupUiStatus.selectingDirectory,
      );
}

final class _RestoreFailureOperations implements VaultBackupOperations {
  const _RestoreFailureOperations(this.error);

  final Object error;

  @override
  Future<VaultBackupResult> exportToDirectory(
    String destinationDirectory, {
    VaultBackupSession? session,
    VaultBackupProgressCallback? onProgress,
  }) {
    throw UnsupportedError('Export is not used by this test.');
  }

  @override
  Future<VaultBackupResult> importFromDirectory(
    String sourceDirectory, {
    VaultBackupSession? session,
    VaultBackupProgressCallback? onProgress,
  }) async {
    throw error;
  }
}

class _FakeAppUpdateService implements AppUpdateService {
  _FakeAppUpdateService({
    AppUpdateStatus status = AppUpdateStatus.upToDate,
    AppUpdateCheck? result,
    this.downloadError,
  }) : result = result ?? _resultFor(status);

  final AppUpdateCheck result;
  final Object? downloadError;
  int checkCalls = 0;
  int downloadCalls = 0;

  @override
  Future<AppUpdateCheck> checkForUpdate() async {
    checkCalls++;
    return result;
  }

  @override
  Future<void> downloadUpdate() async {
    downloadCalls++;
    if (downloadError case final error?) throw error;
  }

  @override
  Future<int?> readCurrentPatchNumber() async => null;
}

AppUpdateCheck _resultFor(AppUpdateStatus status) => switch (status) {
      AppUpdateStatus.upToDate => const AppUpdateCheck.upToDate(),
      AppUpdateStatus.hotUpdateAvailable =>
        const AppUpdateCheck.hotUpdateAvailable(),
      AppUpdateStatus.restartRequired => const AppUpdateCheck.restartRequired(),
      AppUpdateStatus.unavailable => const AppUpdateCheck.unavailable(),
      AppUpdateStatus.appReleaseAvailable => throw ArgumentError.value(
          status,
          'status',
          'A release result must include its version and URI',
        ),
    };

class _FakeExternalUrlLauncher implements ExternalUrlLauncher {
  final List<Uri> openedUris = [];

  @override
  Future<void> open(Uri uri) async {
    openedUris.add(uri);
  }
}

class _FakeAppRestartService implements AppRestartService {
  _FakeAppRestartService({this.error, this.automaticRestartSupported = true});

  final Object? error;
  @override
  final bool automaticRestartSupported;
  int restartCalls = 0;

  @override
  Future<void> restart() async {
    restartCalls++;
    if (error case final restartError?) throw restartError;
  }
}

class _UnlockedLock extends LockController {
  @override
  VaultLockState build() => const VaultLockState(status: LockStatus.unlocked);
}

final class _FakeVaultAccess implements VaultAccess {
  _FakeVaultAccess({
    this.ready = true,
    this.requiresUserGrant = false,
  });

  final bool ready;
  @override
  final bool requiresUserGrant;
  int openSettingsCalls = 0;

  @override
  Future<bool> isReady() async => ready;

  @override
  Future<void> openSettings() async {
    openSettingsCalls++;
  }
}
