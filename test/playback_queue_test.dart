import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:void_tracks/models/song.dart';
import 'package:void_tracks/playback/playback.dart';
import 'package:void_tracks/playback/queue_entry.dart';
import 'package:void_tracks/widgets/player_controls.dart';
import 'package:void_tracks/widgets/playback_queue.dart';

class _Audio extends Fake implements AudioPlayer {
  final events = StreamController<PlaybackEvent>.broadcast(sync: true);
  ConcatenatingAudioSource source = ConcatenatingAudioSource(children: []);
  AudioSource? current;
  int loads = 0;

  List<QueueEntry> get entries =>
      source.sequence.map((item) => item.tag as QueueEntry).toList();
  List<String> get titles => entries.map((entry) => entry.title).toList();
  @override
  int? get currentIndex =>
      current == null ? null : source.children.indexOf(current!);
  @override
  Duration position = Duration.zero;
  @override
  bool playing = false;
  @override
  LoopMode loopMode = LoopMode.all;
  @override
  Future<void> setLoopMode(LoopMode mode) async => loopMode = mode;
  @override
  bool get shuffleModeEnabled => false;
  @override
  bool get hasNext => source.length > 1;
  @override
  bool get hasPrevious => source.length > 1;
  @override
  ProcessingState get processingState => ProcessingState.ready;
  @override
  double get speed => 1;
  @override
  Stream<bool> get playingStream => const Stream.empty();
  @override
  Stream<PlaybackEvent> get playbackEventStream => events.stream;
  @override
  Stream<List<IndexedAudioSource>?> get sequenceStream => const Stream.empty();
  @override
  Stream<SequenceState?> get sequenceStateStream => const Stream.empty();
  @override
  SequenceState get sequenceState =>
      SequenceState(source.sequence, currentIndex ?? 0, [], false, loopMode);
  @override
  Future<Duration?> setAudioSource(
    AudioSource audioSource, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
  }) async {
    loads++;
    source = audioSource as ConcatenatingAudioSource;
    current = source.length == 0 ? null : source[initialIndex ?? 0];
    position = initialPosition ?? Duration.zero;
    return null;
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    if (index != null) current = source[index];
    this.position = position ?? Duration.zero;
    events.add(PlaybackEvent(currentIndex: currentIndex));
  }

  @override
  Future<void> seekToNext() =>
      seek(Duration.zero, index: (currentIndex! + 1) % source.length);
  @override
  Future<void> seekToPrevious() =>
      seek(Duration.zero, index: (currentIndex! - 1) % source.length);
  @override
  Future<void> play() async => playing = true;
  @override
  Future<void> pause() async => playing = false;
  @override
  Future<void> dispose() => events.close();
}

class _PanelPlayback extends Fake implements Playback {
  @override
  final player = _Audio();
  final moves = <(String, String)>[];
  @override
  Future<void> moveUpcoming(QueueEntry entry, QueueEntry target) async {
    moves.add((entry.title, target.title));
  }

  @override
  Future<void> skipToNext() async {}
  @override
  Future<void> skipToPrevious() async {}
  @override
  Future<void> toggle() async {}
}

Song _song(String title, {bool local = false}) => Song(
  id: local ? 'local:$title' : title,
  remoteId: local ? title : null,
  title: title,
  artist: 'Artista',
  album: '',
  audio: local ? Uri.file('/$title.mp3') : Uri.https('music.example', title),
  cover: Uri.file('/cover.jpg'),
  updatedAt: '1',
);

void main() {
  late _Audio audio;
  late Playback playback;
  final songs = ['A', 'B', 'C'].map(_song).toList();

  Future<void> prepare() async {
    audio = _Audio();
    playback = Playback(audioPlayer: audio);
    await playback.initialize();
  }

  test(
    'Riproduci dopo sposta o inserisce in testa senza riavviare il player',
    () async {
      await prepare();
      addTearDown(playback.dispose);
      await playback.select(songs, songs.first, from: 'da «Viaggio»');
      final original = audio.entries.last;
      audio.position = const Duration(seconds: 45);
      await playback.pause();
      await Future.wait([
        playback.playNext(_song('X')),
        playback.playNext(songs.last),
        playback.playNext(_song('Y')),
        playback.playNext(_song('Y')),
      ]);
      expect(audio.titles, ['A', 'Y', 'C', 'X', 'B']);
      expect(audio.entries[2], same(original));
      expect(audio.playing, isFalse);
      expect(audio.position.inSeconds, 45);
      expect(audio.loads, 1);
      expect(songs.map((s) => s.title), ['A', 'B', 'C']);
    },
  );

  test(
    'Avanzamento automatico e comandi avanti e indietro seguono la stessa sequenza',
    () async {
      await prepare();
      addTearDown(playback.dispose);
      await playback.select(songs, songs.first);
      await playback.playNext(_song('X'));
      await playback.playNext(songs.last);
      await audio.seekToNext();
      await audio.seekToNext();
      await playback.skipToNext();
      expect(audio.entries[audio.currentIndex!].title, 'B');
      for (final title in ['X', 'C', 'A', 'B']) {
        await playback.skipToPrevious();
        expect(audio.entries[audio.currentIndex!].title, title);
      }
      await playback.skipToNext();
      await playback.skipToNext();
      expect(audio.entries[audio.currentIndex!].title, 'C');
      expect(audio.titles, ['A', 'C', 'X', 'B']);
      expect(audio.loads, 1);
    },
  );

  test(
    'Niente duplicati tra download, catalogo, brano attuale e brani già passati',
    () async {
      await prepare();
      addTearDown(playback.dispose);
      final offline = _song('A', local: true);
      await playback.select([...songs, offline], songs[1]);
      expect(audio.titles, ['A', 'B', 'C']);
      expect(await playback.playNext(_song('B', local: true)), isFalse);
      audio.position = const Duration(seconds: 15);
      await playback.playNext(offline);
      await playback.playNext(songs.first);
      expect(audio.titles, ['B', 'A', 'C']);
      expect(audio.currentIndex, 0);
      expect(audio.position.inSeconds, 15);
      await playback.playNext(_song('C', local: true));
      expect(audio.titles, ['B', 'C', 'A']);
      expect(audio.loads, 1);
      await playback.select(
        [offline, songs[1], songs[2]],
        songs[2],
        from: 'dai Download',
      );
      await playback.playNext(songs.first);
      expect(audio.titles, ['B', 'C', 'A']);
      expect(audio.entries.last.song, same(offline));
      expect(audio.currentIndex, 1);
    },
  );

  test(
    'Riordino libero, rimozione e salto non cambiano la playlist salvata',
    () async {
      await prepare();
      addTearDown(playback.dispose);
      await playback.select(songs, songs.first);
      await playback.playNext(_song('X'));
      final extra = audio.entries[1];
      await playback.moveUpcoming(extra, audio.entries.last);
      expect(audio.titles, ['A', 'B', 'C', 'X']);
      await playback.removeUpcoming(audio.entries[1]);
      await playback.playUpcoming(extra);
      await playback.removeUpcoming(extra);
      expect(audio.titles, ['A', 'C', 'X']);
      await playback.skipToPrevious();
      expect(audio.entries[audio.currentIndex!].title, 'C');
      expect(songs.map((s) => s.title), ['A', 'B', 'C']);
    },
  );

  test(
    'Un download rimosso non sposta il brano in ascolto e il giro riparte',
    () async {
      await prepare();
      addTearDown(playback.dispose);
      await playback.select(songs, songs.last);
      await playback.playNext(_song('Offline', local: true));
      await playback.playNext(_song('X'));
      await playback.refreshDownloads([]);
      expect(audio.titles, ['A', 'B', 'C', 'X']);
      await playback.skipToNext();
      expect(audio.currentIndex, 3);
      await playback.skipToNext();
      expect(audio.currentIndex, 0);
      expect(audio.titles, ['A', 'B', 'C', 'X']);
    },
  );

  test(
    'Una selezione da una nuova raccolta apre la sua coda completa',
    () async {
      await prepare();
      addTearDown(playback.dispose);
      expect(await playback.playNext(songs.first), isTrue);
      expect(audio.playing, isFalse);
      await playback.playNext(_song('X'));
      expect(audio.titles, ['A', 'X']);
      await playback.select(songs, songs[1]);
      expect(audio.titles, ['A', 'B', 'C']);
      expect(audio.loopMode, LoopMode.all);
      expect(audio.playing, isTrue);
    },
  );

  for (final width in [360.0, 900.0]) {
    testWidgets(
      'Apertura, trascinamento e chiusura della coda a $width punti',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final controls = _PanelPlayback();
        await controls.player.setAudioSource(
          ConcatenatingAudioSource(
            children: [
              QueueEntry(songs.first).source(),
              QueueEntry(_song('X')).source(),
              QueueEntry(_song('Y')).source(),
              for (final song in songs.skip(1)) QueueEntry(song).source(),
            ],
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body:
                  width < 600
                      ? QueueButton(controls)
                      : MiniPlayer(controls, onOpen: () {}),
            ),
          ),
        );
        await tester.tap(find.byTooltip('Apri coda'));
        await tester.pumpAndSettle();
        expect(find.text('Aggiunti da te'), findsNothing);
        expect(find.text('Svuota'), findsNothing);
        expect(find.byType(SliverReorderableList), findsOneWidget);
        expect(find.text('A seguire'), findsOneWidget);
        expect(find.text('X'), findsOneWidget);
        expect(find.byIcon(Icons.menu), findsNWidgets(4));
        for (final index in [0, 1, 2]) {
          final handle = find.byIcon(Icons.menu).at(index);
          final start = tester.getCenter(handle);
          final rowHeight =
              tester.getCenter(find.byIcon(Icons.menu).at(index + 1)).dy -
              start.dy;
          final drag = await tester.startGesture(start);
          await drag.moveBy(Offset(0, rowHeight * .8));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await drag.up();
          await tester.pumpAndSettle();
        }
        expect(controls.moves, [('X', 'Y'), ('Y', 'B'), ('B', 'C')]);
        await tester.tap(find.byType(CloseButton));
        await tester.pumpAndSettle();
        expect(find.text('Coda'), findsNothing);
        await controls.player.dispose();
      },
    );
  }
}
