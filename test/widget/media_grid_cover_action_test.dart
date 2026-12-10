import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privi/application/providers.dart';
import 'package:privi/core/theme/app_theme.dart';
import 'package:privi/data/db/database.dart';
import 'package:privi/data/repositories/album_repository.dart';
import 'package:privi/data/repositories/media_repository.dart';
import 'package:privi/data/services/grid_thumbnail_service.dart';
import 'package:privi/data/services/thumbnail_cache.dart';
import 'package:privi/data/services/vault_storage_service.dart';
import 'package:privi/domain/models/album.dart';
import 'package:privi/domain/models/media_item.dart';
import 'package:privi/l10n/app_localizations.dart';
import 'package:privi/presentation/grid/media_grid_screen.dart';
import 'package:privi/presentation/grid/thumbnail_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _EmptyGridThumbnailService extends GridThumbnailService {
  _EmptyGridThumbnailService()
      : super(
          cache: ThumbnailCache(cacheDir: () async => Directory.systemTemp),
          decodeAsset: (_, __) async => null,
          ensureVaultPoster: (_) async => null,
        );

  @override
  Future<Uint8List?> forVaultItem(MediaItem item, {required int size}) async =>
      null;
}

class _DelayedDeleteRepository extends MediaRepository {
  _DelayedDeleteRepository(this.database)
      : super(database, VaultStorageService());

  final AppDatabase database;
  final deletion = Completer<void>();

  @override
  Future<void> purgeMany(List<String> ids) => deletion.future;
}

class _FakeMoveAlbumRepository extends AlbumRepository {
  _FakeMoveAlbumRepository(super.db, this._albums);

  final List<Album> _albums;
  String? movedSourceAlbumId;
  String? movedTargetAlbumId;
  List<String>? movedMediaIds;

  @override
  Future<List<Album>> listUserAlbums() async => _albums;

  @override
  Future<void> moveMediaToUserAlbum({
    required String sourceAlbumId,
    required String targetAlbumId,
    required List<String> mediaIds,
  }) async {
    movedSourceAlbumId = sourceAlbumId;
    movedTargetAlbumId = targetAlbumId;
    movedMediaIds = List<String>.of(mediaIds);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final video = MediaItem(
    id: 'video-1',
    privatePath: '/missing/video.mp4',
    originalName: 'video.mp4',
    mimeType: 'video/mp4',
    isVideo: true,
    rating: 0,
    dateAdded: DateTime.utc(2026),
    sizeBytes: 1,
  );

  Future<void> openMoreActions(
    WidgetTester tester, {
    required String albumId,
    MediaRepository? mediaRepository,
    AlbumRepository? albumRepository,
  }) async {
    SharedPreferences.setMockInitialValues({
      'media_kind_filter': 'video',
    });
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          gridThumbnailServiceProvider.overrideWithValue(
            _EmptyGridThumbnailService(),
          ),
          albumMediaProvider.overrideWith(
            (ref, id) => Stream.value([video]),
          ),
          if (mediaRepository != null)
            mediaRepositoryProvider.overrideWithValue(mediaRepository),
          if (albumRepository != null)
            albumRepositoryProvider.overrideWithValue(albumRepository),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaGridScreen(albumId: albumId, title: 'Album'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.longPress(find.byType(ThumbnailTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
  }

  testWidgets('system album does not offer the unsupported cover action',
      (tester) async {
    await openMoreActions(tester, albumId: SystemAlbumIds.all);

    expect(find.text('Set as cover'), findsNothing);
    expect(find.text('Move to album'), findsOneWidget);
  });

  testWidgets('user album offers the cover action for a selected video',
      (tester) async {
    await openMoreActions(tester, albumId: 'user-album');

    expect(find.text('Set as cover'), findsOneWidget);
  });

  testWidgets('favorites offers the cover action for a selected video',
      (tester) async {
    await openMoreActions(tester, albumId: SystemAlbumIds.favorites);

    expect(find.text('Set as cover'), findsOneWidget);
  });

  testWidgets('recycle deletion shows progress until the batch completes',
      (tester) async {
    final repository = _DelayedDeleteRepository(AppDatabase.memory());
    addTearDown(repository.database.close);
    await openMoreActions(
      tester,
      albumId: SystemAlbumIds.recycle,
      mediaRepository: repository,
    );

    await tester.tap(find.text('Delete forever'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Delete forever'),
      ),
      findsOneWidget,
    );

    repository.deletion.complete();
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Deleted 1 forever'), findsOneWidget);
  });

  testWidgets('move to album sheet scrolls many albums without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(600, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.memory();
    addTearDown(database.close);
    final albums = List<Album>.generate(
      30,
      (index) {
        final n = (index + 1).toString().padLeft(2, '0');
        return Album(
          id: 'album-$n',
          name: 'Album $n',
          isSystem: false,
          createdAt: DateTime.utc(2026, 1, 1 + index),
        );
      },
    );
    final albumRepo = _FakeMoveAlbumRepository(database, albums);

    await openMoreActions(
      tester,
      albumId: 'album-01',
      albumRepository: albumRepo,
    );
    await tester.tap(find.text('Move to album'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final listFinder = find.byKey(const ValueKey('move-to-album-list'));
    expect(listFinder, findsOneWidget);
    expect(find.text('Album 01'), findsNothing);

    final scrollable = find.descendant(
      of: listFinder,
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Album 30'),
      300,
      scrollable: scrollable,
    );
    await tester.tap(find.text('Album 30'));
    await tester.pumpAndSettle();

    expect(albumRepo.movedSourceAlbumId, 'album-01');
    expect(albumRepo.movedTargetAlbumId, 'album-30');
    expect(albumRepo.movedMediaIds, ['video-1']);
  });

  testWidgets('move to album sheet filters albums by search query',
      (tester) async {
    tester.view.physicalSize = const Size(600, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.memory();
    addTearDown(database.close);
    final albums = List<Album>.generate(
      20,
      (index) {
        final n = (index + 1).toString().padLeft(2, '0');
        return Album(
          id: 'album-$n',
          name: 'Album $n',
          isSystem: false,
          createdAt: DateTime.utc(2026, 1, 1 + index),
        );
      },
    );
    final albumRepo = _FakeMoveAlbumRepository(database, albums);

    await openMoreActions(
      tester,
      albumId: 'album-01',
      albumRepository: albumRepo,
    );
    await tester.tap(find.text('Move to album'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('move-to-album-search')),
      '18',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Album 18'));
    await tester.pumpAndSettle();

    expect(albumRepo.movedTargetAlbumId, 'album-18');
    expect(albumRepo.movedMediaIds, ['video-1']);
  });
}
