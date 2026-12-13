import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:void_tracks/app.dart';
import 'package:void_tracks/data/catalog.dart';
import 'package:void_tracks/data/downloads.dart';
import 'package:void_tracks/data/playlists.dart';
import 'package:void_tracks/models/playlist.dart';
import 'package:void_tracks/models/song.dart';
import 'package:void_tracks/playback/playback.dart';
import 'package:void_tracks/playback/queue_entry.dart';
import 'package:void_tracks/settings/library_view.dart';
import 'package:void_tracks/settings/theme_preference.dart';
import 'package:void_tracks/widgets/desktop_player.dart';
import 'package:void_tracks/widgets/library_grid.dart';
import 'package:void_tracks/widgets/library_sidebar.dart';
import 'package:void_tracks/widgets/playback_queue.dart';
import 'package:void_tracks/widgets/player_controls.dart';

final tracks = [
  for (final title in [
    'Demons',
    'Everyday',
    'Peso',
    'Self Care',
    'Good News',
    'Blue World',
  ])
    Song(
      id: title,
      title: title,
      artist: title.startsWith('D') ? r'A$AP Rocky' : 'Artista',
      album: 'Album di prova',
      audio: Uri.file('/$title.mp3'),
      cover: Uri.file('/$title.jpg'),
      updatedAt: '1',
    ),
];

class _Catalog extends Fake implements Catalog {
  @override
  Future<List<Song>> load() async => tracks;
}

class _Downloads extends ChangeNotifier implements Downloads {
  @override
  DownloadStatus status(Song song) => DownloadStatus.saved;
  @override
  List<Song> get songs => tracks.take(2).toList();
  @override
  Iterable<Song> get playableSongs => songs;
  @override
  Future<void> linkLegacy(List<Song> catalog) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Playlists extends Fake implements Playlists {
  @override
  Stream<Playlist?> watchFavorites() => watch().map((items) => items.first);
  @override
  Stream<List<Playlist>> watch() => Stream.value([
    Playlist()
      ..id = Playlist.favoritesId
      ..name = 'Brani preferiti',
    Playlist()
      ..id = 1
      ..name = 'In macchina'
      ..entries = tracks.map(PlaylistEntry.fromSong).toList(),
  ]);
  (int, String, String?)? movement;
  @override
  Future<void> move(int id, String songId, String? beforeId) async {
    movement = (id, songId, beforeId);
  }
}

class _Audio extends Fake implements AudioPlayer {
  @override
  Stream<SequenceState?> get sequenceStateStream => const Stream.empty();
  @override
  final sequenceState = SequenceState(
    [
      for (final song in tracks)
        QueueEntry(song).source() as IndexedAudioSource,
    ],
    0,
    [],
    false,
    LoopMode.all,
  );
  @override
  Stream<bool> get playingStream => const Stream.empty();
  @override
  bool get playing => false;
  @override
  Stream<double> get volumeStream => const Stream.empty();
  @override
  double get volume => .6;
  @override
  Stream<Duration?> get durationStream => const Stream.empty();
  @override
  Duration get duration => const Duration(minutes: 4);
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Duration get position => const Duration(minutes: 1);
}

class _Playback extends Fake implements Playback {
  @override
  final player = _Audio();
  @override
  Stream<Object> get errors => const Stream.empty();
  List<Song>? selected;
  Song? next;
  @override
  Future<bool> playNext(Song song) async {
    next = song;
    return true;
  }

  @override
  Future<void> select(
    List<Song> songs,
    Song song, {
    String from = 'dal Catalogo',
  }) async {
    selected = songs;
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  late _Playback playback;
  late _Playlists playlists;
  late SharedPreferences prefs;
  Future<void> mount(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    playback = _Playback();
    playlists = _Playlists();
    await tester.pumpWidget(
      VoidTracksApp(
        catalog: _Catalog(),
        playlists: playlists,
        downloads: _Downloads(),
        playback: playback,
        themePreference: ThemePreference(prefs),
        viewPreference: LibraryViewPreference(prefs),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Mac: vista condivisa, ricerca e coda affiancata durante il ridimensionamento',
    (tester) async {
      await mount(tester, const Size(1280, 800));
      expect(find.byType(DesktopPlayer), findsOneWidget);
      expect(tester.getSize(find.byType(DesktopPlayer)).height, lessThan(120));
      expect(find.byType(LibraryGrid), findsNothing);
      await tester.enterText(find.byType(TextField), 'Everyday');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Griglia'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCard), findsOneWidget);
      await tester.tap(find.byType(LibraryCard));
      expect(playback.selected, tracks);
      await prefs.reload();
      expect(LibraryViewPreference(prefs).value, LibraryView.grid);
      await tester.tap(find.byTooltip('Apri coda'));
      await tester.pumpAndSettle();
      expect(find.byType(QueuePanel), findsOneWidget);
      await tester.tap(find.byTooltip('Download'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCard), findsNWidgets(2));
      await tester.tap(find.byTooltip('Catalogo'));
      await tester.pumpAndSettle();
      for (final width in [980.0, 800.0, 760.0, 600.0, 460.0, 1280.0]) {
        tester.view.physicalSize = Size(width, 620);
        await tester.pumpAndSettle();
        expect(find.byType(LibraryCard), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.byType(QueuePanel), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'iPad: griglia iniziale, playlist riordinabile e passaggio a elenco',
    (tester) async {
      await mount(tester, const Size(1180, 820));
      expect(find.byType(LibraryGrid), findsOneWidget);
      await tester.tap(find.byTooltip('Playlist'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCard), findsNWidgets(2));
      await tester.tap(find.text('In macchina'));
      await tester.pumpAndSettle();
      final handles = find.byIcon(Icons.menu);
      await tester.drag(
        handles.first,
        tester.getCenter(handles.at(1)) - tester.getCenter(handles.first),
      );
      await tester.pumpAndSettle();
      expect(playlists.movement, (1, 'Demons', 'Peso'));
      await tester.tap(find.byTooltip('Elenco'));
      await tester.pumpAndSettle();
      expect(find.byType(ReorderableListView), findsOneWidget);
      await prefs.reload();
      expect(LibraryViewPreference(prefs).value, LibraryView.list);
      tester.view.physicalSize = const Size(820, 1180);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Catalogo'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryGrid), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('Un solo comando per la coda, disattivato sul brano corrente', (
    tester,
  ) async {
    await mount(tester, const Size(360, 800));
    final options = find.byTooltip('Opzioni brano');
    await tester.tap(options.at(1));
    await tester.pumpAndSettle();
    expect(find.text('Aggiungi alla coda'), findsNothing);
    expect(find.text('Salva in una playlist'), findsOneWidget);
    await tester.tap(find.text('Riproduci dopo'));
    await tester.pumpAndSettle();
    expect(playback.next, tracks[1]);
    await tester.tap(options.first);
    await tester.pumpAndSettle();
    final tile = tester.widget<ListTile>(
      find.widgetWithText(ListTile, 'Riproduci dopo'),
    );
    expect(tile.enabled, isFalse);
  });

  testWidgets(
    'Telefono: elenco e mini-player anche in orizzontale',
    (tester) async {
      await mount(tester, const Size(360, 800));
      for (final size in [const Size(360, 800), const Size(800, 360)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(find.byType(ViewSwitch), findsNothing);
        expect(find.byType(LibrarySidebar), findsNothing);
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.byType(MiniPlayer), findsOneWidget);
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
