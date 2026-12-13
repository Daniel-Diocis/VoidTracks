import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:void_tracks/data/downloads.dart';
import 'package:void_tracks/models/song.dart';
import 'package:void_tracks/screens/catalog_screen.dart';
import 'package:void_tracks/screens/downloads_screen.dart';
import 'package:void_tracks/settings/theme_preference.dart';

class _Downloads extends ChangeNotifier implements Downloads {
  @override
  final songs = <Song>[];
  final saved = <String>[];
  @override
  Future<void> linkLegacy(List<Song> catalog) async {}
  @override
  DownloadStatus status(Song song) => DownloadStatus.available;
  @override
  Future<void> save(Song song) async => saved.add(song.id);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('La ricerca nei download mantiene la coda locale completa', (
    tester,
  ) async {
    final downloads = _Downloads();
    for (final title in ['Demons', 'Everyday', 'Peso']) {
      downloads.songs.add(
        Song(
          id: 'local:$title',
          title: title,
          artist: r'A$AP Rocky',
          album: '',
          audio: Uri.file('/downloads/$title.mp3'),
          cover: Uri(),
          updatedAt: '1',
        ),
      );
    }
    List<Song>? queue;
    Song? playing;
    await tester.pumpWidget(
      MaterialApp(
        home: DownloadsScreen(
          downloads: downloads,
          onSongMenu: (_) {},
          onOpenSettings: () {},
          onSelect: (songs, selected) {
            queue = songs;
            playing = selected;
          },
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'everyday');
    await tester.pump();
    expect(find.text('Demons'), findsNothing);
    expect(find.text('Peso'), findsNothing);
    await tester.tap(find.text('Everyday'));
    expect(playing, downloads.songs[1]);
    expect(queue, downloads.songs);
  });

  testWidgets(
    'Su iOS le opzioni brano e il suggerimento funzionano senza clic',
    (tester) async {
      final sounds = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemSound.play') sounds.add(call);
          return null;
        },
      );
      final song = Song(
        id: '1',
        title: 'Brano',
        artist: 'Artista',
        album: '',
        audio: Uri.parse('https://music.example/1.mp3'),
        cover: Uri(),
        updatedAt: '1',
      );
      var menus = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(Brightness.light),
          home: CatalogScreen(
            downloads: _Downloads(),
            load: () async => [song],
            onSongMenu: (_) => menus++,
            onSelect: (_, __) {},
            onOpenSettings: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final options = find.byTooltip('Opzioni brano');
      await tester.longPress(options);
      await tester.pump();
      expect(find.text('Opzioni brano'), findsOneWidget);
      expect(menus, 0);
      await tester.tap(options);
      await tester.longPress(find.text('Brano'));
      await tester.pumpAndSettle();
      expect(menus, 2);
      expect(sounds, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'Il catalogo permette di riprovare, cercare e ascoltare prima del download',
    (tester) async {
      final downloads = _Downloads();
      final song = Song(
        id: '1',
        title: 'Brano',
        artist: 'Artista, Ospite',
        album: '',
        audio: Uri.parse('https://music.example/1.mp3'),
        cover: Uri.parse('https://cover.example/1.jpg'),
        updatedAt: '1',
      );
      final nextSong = Song(
        id: '2',
        title: 'Successivo',
        artist: 'Artista',
        album: '',
        audio: Uri.parse('https://music.example/2.mp3'),
        cover: Uri(),
        updatedAt: '1',
      );
      var attempts = 0;
      Song? playing;
      Song? options;
      await tester.pumpWidget(
        MaterialApp(
          home: CatalogScreen(
            downloads: downloads,
            onSongMenu: (song) => options = song,
            onOpenSettings: () {},
            load: () async {
              if (attempts++ == 0) throw StateError('offline');
              return [song, nextSong];
            },
            onSelect: (queue, selected) {
              expect(queue, [song, nextSong]);
              playing = selected;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Riprova'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'ospite');
      await tester.pump();
      expect(find.text('Successivo'), findsNothing);
      expect(find.byIcon(Icons.play_arrow), findsNothing);
      await tester.tap(find.text('Brano'));
      expect(playing, song);
      expect(playing?.audio.scheme, 'https');
      expect(downloads.saved, isEmpty);
      await tester.tap(find.byTooltip('Opzioni brano'));
      await tester.pumpAndSettle();
      expect(options, song);
      expect(downloads.saved, isEmpty);
    },
  );
}
