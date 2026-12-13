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
  Future<void> play() async => playing = true;
  @override
  Future<void> pause() async => playing = false;
  @override
  Future<void> dispose() => events.close();
}

class _PanelPlayback extends Fake implements Playback {
  @override
  final player = _Audio();
  @override
  String get origin => 'dai Download';
  bool cleared = false;
  final moves = <(String, String)>[];
  @override
  Future<void> moveUpcoming(QueueEntry entry, QueueEntry target) async {
    moves.add((entry.title, target.title));
  }

  @override
  Future<void> clearAdded() async => cleared = true;
  @override
  Future<void> skipToNext() async {}
  @override
  Future<void> skipToPrevious() async {}
  @override
  Future<void> toggle() async {}
}

Song _song(String title, {bool local = false}) => Song(
  id: title,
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
    'Le aggiunte vengono consumate una sola volta e riparte la playlist',
    () async {
      await prepare();
      addTearDown(playback.dispose);
      await playback.select(songs, songs.first, from: 'da «Viaggio»');
      audio.position = const Duration(seconds: 45);
      await playback.pause();
      await Future.wait([
        playback.enqueue(_song('X'), next: false),
        playback.enqueue(_song('Y'), next: false),
        playback.enqueue(_song('Z'), next: true),
      ]);
      expect(audio.titles, ['A', 'Z', 'X', 'Y', 'B', 'C']);
      expect(audio.playing, isFalse);
      expect(audio.position.inSeconds, 45);
      await playback.play();
      for (final name in ['Z', 'X', 'Y', 'B']) {
        await audio.seekToNext();
        expect(audio.entries[audio.currentIndex!].title, name);
      }
      await playback.pause();
      expect(audio.titles, ['A', 'B', 'C']);
      expect(playback.origin, 'da «Viaggio»');
      expect(audio.loads, 1);
    },
  );

  test(
    'Riordino, rimozione e svuota distinguono le copie dello stesso brano',
    () async {
      await prepare();
      addTearDown(playback.dispose);
      await playback.select(songs, songs.first);
      await playback.enqueue(songs.last, next: false);
      await playback.enqueue(songs.last, next: false);
      final second = audio.entries[2];
      await playback.moveUpcoming(second, audio.entries[1]);
      expect(audio.entries[1], same(second));
      await playback.removeUpcoming(second);
      await playback.removeUpcoming(second);
      expect(audio.titles, ['A', 'C', 'B', 'C']);
      await playback.moveUpcoming(audio.entries.last, audio.entries[2]);
      await playback.clearAdded();
      expect(audio.titles, ['A', 'C', 'B']);
      expect(songs.map((s) => s.title), ['A', 'B', 'C']);
      expect(audio.loads, 1);
    },
  );

  test(
    'Un download rimosso non sposta il brano in ascolto e il giro riparte',
    () async {
      await prepare();
      addTearDown(playback.dispose);
      await playback.select(songs, songs.last);
      await playback.enqueue(_song('Offline', local: true), next: true);
      await playback.enqueue(_song('X'), next: false);
      await playback.refreshDownloads([]);
      expect(audio.titles, ['A', 'B', 'C', 'X']);
      await playback.skipToNext();
      expect(audio.currentIndex, 3);
      await playback.skipToNext();
      await playback.pause();
      expect(audio.currentIndex, 0);
      expect(audio.titles, ['A', 'B', 'C']);
    },
  );

  test(
    'Precedente mantiene le richieste anche tornando a fine catalogo',
    () async {
      await prepare();
      addTearDown(playback.dispose);
      await playback.select(songs, songs[1]);
      await playback.enqueue(_song('X'), next: true);
      await playback.skipToPrevious();
      expect(audio.currentIndex, 0);
      expect(audio.titles, ['A', 'X', 'B', 'C']);
      await playback.skipToPrevious();
      expect(audio.currentIndex, 2);
      expect(audio.titles, ['A', 'B', 'C', 'X']);
      await playback.skipToNext();
      expect(audio.entries[audio.currentIndex!].title, 'X');
    },
  );

  test('La coda può iniziare senza un brano in riproduzione', () async {
    await prepare();
    addTearDown(playback.dispose);
    expect(await playback.enqueue(songs.first, next: false), isTrue);
    expect(audio.playing, isFalse);
    expect(audio.loopMode, LoopMode.off);
    await playback.enqueue(_song('X'), next: false);
    await playback.select(songs, songs[1]);
    expect(audio.titles, ['A', 'B', 'X', 'C']);
    expect(audio.loopMode, LoopMode.all);
    expect(audio.playing, isTrue);
  });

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
              QueueEntry(_song('X'), manual: true).source(),
              QueueEntry(_song('Y'), manual: true).source(),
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
        expect(find.text('Aggiunti da te'), findsOneWidget);
        expect(find.text('A seguire dai Download'), findsOneWidget);
        expect(find.text('X'), findsOneWidget);
        expect(find.byIcon(Icons.menu), findsNWidgets(4));
        for (final index in [0, 2]) {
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
        expect(controls.moves, [('X', 'Y'), ('B', 'C')]);
        await tester.tap(find.text('Svuota'));
        await tester.pumpAndSettle();
        expect(controls.cleared, isTrue);
        await tester.tap(find.byType(CloseButton));
        await tester.pumpAndSettle();
        expect(find.text('Coda'), findsNothing);
        await controls.player.dispose();
      },
    );
  }
}
