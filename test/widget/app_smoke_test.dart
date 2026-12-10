import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:privi/app.dart';
import 'package:privi/application/gallery/gallery_controller.dart';
import 'package:privi/application/lock/lock_controller.dart';
import 'package:privi/application/media/album_list_preferences.dart';
import 'package:privi/application/media/visible_folder_view_preferences.dart';
import 'package:privi/application/player/picture_in_picture_controller.dart';
import 'package:privi/application/providers.dart';
import 'package:privi/application/settings/settings_controller.dart';
import 'package:privi/data/db/database.dart';
import 'package:privi/data/repositories/album_repository.dart';
import 'package:privi/data/services/biometric_service.dart';
import 'package:privi/data/services/security_service.dart';
import 'package:privi/domain/enums.dart';
import 'package:privi/domain/models/album.dart';
import 'package:privi/domain/models/album_group.dart';
import 'package:privi/domain/models/album_view.dart';
import 'package:privi/domain/models/group_view.dart';
import 'package:privi/domain/models/media_item.dart';
import 'package:privi/domain/models/shelf_entry.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSecurity extends SecurityService {
  _FakeSecurity() : super();

  bool _has = false;
  bool bio = false;
  String _kind = SecurityService.kindPattern;

  @override
  Future<bool> hasCredential() async => _has;

  @override
  Future<bool> hasPin() async => _has;

  @override
  Future<String> lockKind() async => _kind;

  @override
  Future<void> setPattern(String pattern) async {
    _has = true;
    _kind = SecurityService.kindPattern;
  }

  @override
  Future<bool> verifyPattern(String pattern) async =>
      _has && pattern.split('-').length >= 4;

  @override
  Future<void> setPin(String pin) async {
    _has = true;
    _kind = SecurityService.kindPin;
  }

  @override
  Future<bool> verifyPin(String pin) async => _has && pin.length >= 4;

  @override
  Future<bool> isBiometricEnabled() async => bio;

  @override
  Future<void> setBiometricEnabled(bool enabled) async {
    bio = enabled;
  }
}

class _FakeBio extends BiometricService {
  @override
  Future<bool> isHardwareAvailable() async => false;

  @override
  Future<bool> authenticate({
    String reason = 'Unlock Privi',
    bool biometricOnly = true,
    String signInTitle = 'Privi',
    String biometricHint = 'Verify identity',
    String cancelButton = 'Cancel',
  }) async =>
      false;
}

class _TestPip extends PictureInPictureController {
  @override
  PictureInPictureState build() => const PictureInPictureState();

  void showVideoOnly({required bool granted, required bool active}) {
    state = PictureInPictureState(grantActive: granted, isActive: active);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('App boots into lock setup with dark theme', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final database = AppDatabase.memory();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        databaseProvider.overrideWithValue(database),
        securityServiceProvider.overrideWithValue(_FakeSecurity()),
        biometricServiceProvider.overrideWithValue(_FakeBio()),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await database.close();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PrivateHeartApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Draw a pattern'), findsOneWidget);
    final MaterialApp app = tester.widget(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });

  testWidgets('Visible|Invisible shell + mosaic tiles', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.utc(2026, 1, 1);
    final views = [
      AlbumView(
        album: Album(
          id: SystemAlbumIds.all,
          name: 'All Media',
          isSystem: true,
          createdAt: now,
          systemKind: SystemAlbumKind.all,
        ),
        count: 12,
      ),
      AlbumView(
        album: Album(
          id: SystemAlbumIds.favorites,
          name: 'Favorites',
          isSystem: true,
          createdAt: now,
          systemKind: SystemAlbumKind.favorites,
        ),
        count: 3,
      ),
      AlbumView(
        album: Album(
          id: 'user-1',
          name: 'paris',
          isSystem: false,
          createdAt: now,
        ),
        count: 4,
      ),
      AlbumView(
        album: Album(
          id: SystemAlbumIds.recycle,
          name: 'Recycle Bin',
          isSystem: true,
          createdAt: now,
          systemKind: SystemAlbumKind.recycle,
        ),
        count: 0,
      ),
    ];

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final database = AppDatabase.memory();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        databaseProvider.overrideWithValue(database),
        securityServiceProvider.overrideWithValue(_FakeSecurity()),
        biometricServiceProvider.overrideWithValue(_FakeBio()),
        lockControllerProvider.overrideWith(_UnlockedLock.new),
        albumsProvider.overrideWith((ref) => Stream.value(views)),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await database.close();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PrivateHeartApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Visible'), findsOneWidget);
    expect(find.text('Invisible'), findsOneWidget);
    expect(find.text('All Media'), findsOneWidget);
    expect(find.text('Favorites'), findsOneWidget);
    expect(find.text('New album'), findsOneWidget);
    expect(find.text('paris'), findsOneWidget);
    expect(find.text('Recycle Bin'), findsOneWidget);

    expect(find.byTooltip('List'), findsOneWidget);
    await tester.tap(find.byTooltip('List'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('invisible-album-list')), findsOneWidget);
  });

  testWidgets('Visible and Invisible expose isolated list toggles',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final database = AppDatabase.memory();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        databaseProvider.overrideWithValue(database),
        securityServiceProvider.overrideWithValue(_FakeSecurity()),
        biometricServiceProvider.overrideWithValue(_FakeBio()),
        lockControllerProvider.overrideWith(_UnlockedLock.new),
        albumsProvider.overrideWith((ref) => Stream.value(const [])),
        galleryPermissionProvider.overrideWith(
          (ref) async => PermissionState.authorized,
        ),
        galleryFoldersProvider.overrideWith(
          (ref) async => const [
            GalleryFolder(id: 'camera', name: 'Camera', count: 12),
          ],
        ),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await database.close();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PrivateHeartApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('List'), findsOneWidget);
    expect(find.byKey(const ValueKey('invisible-album-grid')), findsOneWidget);

    await tester.tap(find.text('Visible'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('List'), findsOneWidget);
    expect(find.byKey(const ValueKey('visible-folder-grid')), findsOneWidget);

    await tester.tap(find.byTooltip('List'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('visible-folder-list')), findsOneWidget);
    expect(
      container.read(visibleFolderViewPreferencesProvider),
      AlbumViewMode.list,
    );
    expect(
      container.read(albumListPreferencesProvider).viewMode,
      AlbumViewMode.mosaic,
    );

    await tester.tap(find.text('Invisible'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('List'), findsOneWidget);
    expect(find.byKey(const ValueKey('invisible-album-grid')), findsOneWidget);

    await tester.tap(find.byTooltip('List'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('invisible-album-list')), findsOneWidget);
    expect(
      container.read(visibleFolderViewPreferencesProvider),
      AlbumViewMode.list,
    );

    await tester.tap(find.text('Visible'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Mosaic'), findsOneWidget);
    expect(find.byKey(const ValueKey('visible-folder-list')), findsOneWidget);
  });

  testWidgets('root lock covers pushed routes and preserves the selected tab',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final database = AppDatabase.memory();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        databaseProvider.overrideWithValue(database),
        securityServiceProvider.overrideWithValue(_FakeSecurity()),
        biometricServiceProvider.overrideWithValue(_FakeBio()),
        lockControllerProvider.overrideWith(_UnlockedLock.new),
        pictureInPictureControllerProvider.overrideWith(_TestPip.new),
        albumsProvider.overrideWith((ref) => Stream.value(const [])),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await database.close();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PrivateHeartApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Visible'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);

    final routeClosed = Navigator.of(tester.element(find.byType(TabBar))).push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(
          body: Center(child: Text('Private route')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Private route'), findsOneWidget);

    container.read(lockControllerProvider.notifier).lock();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('vault-lock-overlay')), findsOneWidget);
    expect(
      tester
          .widget<IgnorePointer>(
            find.byKey(const ValueKey('vault-content-interaction')),
          )
          .ignoring,
      isTrue,
    );

    final pip =
        container.read(pictureInPictureControllerProvider.notifier) as _TestPip;
    pip.showVideoOnly(granted: true, active: true);
    await tester.pump();
    expect(find.byKey(const ValueKey('pip-video-only')), findsOneWidget);
    expect(find.byKey(const ValueKey('vault-lock-overlay')), findsNothing);
    expect(find.text('Private route'), findsNothing);
    expect(find.text('Private route', skipOffstage: false), findsOneWidget);
    expect(container.read(lockControllerProvider).status, LockStatus.locked);

    // Revoked-but-still-pinned renders black, never credential widgets.
    pip.showVideoOnly(granted: false, active: true);
    await tester.pump();
    expect(find.byKey(const ValueKey('pip-video-only')), findsOneWidget);
    expect(find.byKey(const ValueKey('vault-lock-overlay')), findsNothing);
    pip.showVideoOnly(granted: false, active: false);
    await tester.pump();
    expect(find.byKey(const ValueKey('vault-lock-overlay')), findsOneWidget);

    await container.read(lockControllerProvider.notifier).enterAppAfterSetup();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('vault-lock-overlay')), findsNothing);
    expect(find.text('Private route'), findsOneWidget);

    Navigator.of(tester.element(find.text('Private route'))).pop();
    await routeClosed;
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);
  });

  testWidgets('collection row swipe opens management without removal',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final group = GroupView(
      group: AlbumGroup(
        id: 'group-1',
        name: 'Series',
        createdAt: DateTime.utc(2026, 1, 1),
      ),
      members: const [],
      totalCount: 0,
      maxRating: 0,
    );
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final database = AppDatabase.memory();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        databaseProvider.overrideWithValue(database),
        securityServiceProvider.overrideWithValue(_FakeSecurity()),
        biometricServiceProvider.overrideWithValue(_FakeBio()),
        lockControllerProvider.overrideWith(_UnlockedLock.new),
        albumShelfProvider.overrideWithValue(
          AsyncData(
            AlbumShelf(
              systemViews: const [],
              entries: [GroupEntry(group)],
              groups: [group],
            ),
          ),
        ),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await database.close();
    });
    await container
        .read(albumListPreferencesProvider.notifier)
        .setViewMode(AlbumViewMode.list);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PrivateHeartApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.text('Series'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Manage collection'), findsOneWidget);
    expect(find.text('Series'), findsOneWidget);
  });

  testWidgets('persisted settings are available on the first frame',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'flag_secure': false,
      'grid_columns': 5,
      'locale_code': 'zh_HK',
    });
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
      ],
    );
    addTearDown(container.dispose);

    final initial = container.read(settingsControllerProvider);
    expect(initial.flagSecure, isFalse);
    expect(initial.gridColumns, 5);
    expect(initial.localeCode, 'zh_HK');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, child) {
              final settings = ref.watch(settingsControllerProvider);
              return Text(
                '${settings.flagSecure}|${settings.gridColumns}|${settings.localeCode}',
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('false|5|zh_HK'), findsOneWidget);
  });

  testWidgets('New album button creates an empty album visible on shelf',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final database = AppDatabase.memory();
    final repo = _InMemoryAlbumRepository(database);
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        databaseProvider.overrideWithValue(database),
        albumRepositoryProvider.overrideWithValue(repo),
        albumMediaProvider.overrideWith(
          (ref, albumId) => Stream.value(const <MediaItem>[]),
        ),
        securityServiceProvider.overrideWithValue(_FakeSecurity()),
        biometricServiceProvider.overrideWithValue(_FakeBio()),
        lockControllerProvider.overrideWith(_UnlockedLock.new),
      ],
    );
    addTearDown(() async {
      await repo.dispose();
      container.dispose();
      await database.close();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PrivateHeartApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('New album'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    await tester.enterText(find.byType(TextField), 'Vacation');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Album created'), findsOneWidget);
    expect(find.text('Vacation'), findsOneWidget);

    await tester.tap(find.text('Vacation'));
    await tester.pumpAndSettle();
    expect(find.text('No media yet'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('List'));
    await tester.pumpAndSettle();
    expect(find.text('New album'), findsOneWidget);
    expect(find.text('Vacation'), findsOneWidget);
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'New album'),
        matching: find.text('0 items'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Vacation'),
        matching: find.text('0 items'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('New vault album from Visible menu switches to Invisible shelf',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final database = AppDatabase.memory();
    final repo = _InMemoryAlbumRepository(database);
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        databaseProvider.overrideWithValue(database),
        albumRepositoryProvider.overrideWithValue(repo),
        securityServiceProvider.overrideWithValue(_FakeSecurity()),
        biometricServiceProvider.overrideWithValue(_FakeBio()),
        lockControllerProvider.overrideWith(_UnlockedLock.new),
        galleryPermissionProvider.overrideWith(
          (ref) async => PermissionState.authorized,
        ),
        galleryFoldersProvider.overrideWith(
          (ref) async => const [
            GalleryFolder(id: 'camera', name: 'Camera', count: 2),
          ],
        ),
      ],
    );
    addTearDown(() async {
      await repo.dispose();
      container.dispose();
      await database.close();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PrivateHeartApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Visible'));
    await tester.pumpAndSettle();
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New vault album'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Secret');
    await tester.pump();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 1);
    expect(find.text('Album created'), findsOneWidget);
    expect(find.text('Secret'), findsOneWidget);
  });
}

class _InMemoryAlbumRepository extends AlbumRepository {
  _InMemoryAlbumRepository(super.db) {
    final now = DateTime.utc(2026, 1, 1);
    _views.addAll([
      AlbumView(
        album: Album(
          id: SystemAlbumIds.all,
          name: 'All Media',
          isSystem: true,
          createdAt: now,
          systemKind: SystemAlbumKind.all,
        ),
        count: 0,
      ),
      AlbumView(
        album: Album(
          id: SystemAlbumIds.favorites,
          name: 'Favorites',
          isSystem: true,
          createdAt: now,
          systemKind: SystemAlbumKind.favorites,
        ),
        count: 0,
      ),
      AlbumView(
        album: Album(
          id: SystemAlbumIds.recycle,
          name: 'Recycle Bin',
          isSystem: true,
          createdAt: now,
          systemKind: SystemAlbumKind.recycle,
        ),
        count: 0,
      ),
    ]);
  }

  final _views = <AlbumView>[];
  final _controller = StreamController<List<AlbumView>>.broadcast();
  var _seq = 0;

  @override
  Stream<List<AlbumView>> watchAlbumViewsReactive({bool? isVideo}) {
    return Stream.multi((controller) {
      controller.add(List.unmodifiable(_views));
      final sub = _controller.stream.listen(controller.add);
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<Album> createUserAlbum(String name) async {
    final trimmed = name.trim();
    final id = 'user-${++_seq}';
    final album = Album(
      id: id,
      name: trimmed,
      isSystem: false,
      createdAt: DateTime.utc(2026, 1, 1 + _seq),
    );
    _views.add(AlbumView(album: album, count: 0, totalCount: 0));
    _controller.add(List.unmodifiable(_views));
    return album;
  }

  Future<void> dispose() => _controller.close();
}

class _UnlockedLock extends LockController {
  @override
  VaultLockState build() => const VaultLockState(status: LockStatus.unlocked);
}
