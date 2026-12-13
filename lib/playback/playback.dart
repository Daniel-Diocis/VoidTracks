import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

import '../models/song.dart';
import 'queue_entry.dart';

class Playback extends BaseAudioHandler with SeekHandler {
  final AudioPlayer player;
  final _errors = StreamController<Object>.broadcast();
  Stream<Object> get errors => _errors.stream;
  ConcatenatingAudioSource _playlist = ConcatenatingAudioSource(children: []);
  String _origin = 'dal Catalogo';

  QueueEntry _entry(int index) =>
      (_playlist[index] as IndexedAudioSource).tag as QueueEntry;

  List<QueueEntry> get _entries => List.generate(_playlist.length, _entry);
  int get _index => player.currentIndex ?? 0;

  Song? queuedSong(String id) =>
      _entries.where((entry) => entry.id == id).firstOrNull?.song;
  Future<void> _pending = Future.value();
  final _subscriptions = <StreamSubscription<dynamic>>[];

  Playback({AudioPlayer? audioPlayer}) : player = audioPlayer ?? AudioPlayer();

  Future<void> initialize() async {
    await player.setLoopMode(LoopMode.all);
    _subscriptions.add(
      player.sequenceStream.listen((sources) {
        queue.add([
          for (final source in sources ?? <IndexedAudioSource>[])
            source.tag as MediaItem,
        ]);
        _publishEvent(player.playbackEvent);
      }),
    );
    _subscriptions.add(
      player.playbackEventStream.listen(
        _publishEvent,
        onError: (Object error) {
          _errors.add(error);
          playbackState.add(
            playbackState.value.copyWith(
              processingState: AudioProcessingState.error,
              errorCode: error is PlayerException ? error.code : 1,
              errorMessage: error.toString(),
            ),
          );
        },
      ),
    );
  }

  void _publishEvent(PlaybackEvent event) {
    final items = queue.value;
    final index = event.currentIndex;
    MediaItem? item;
    if (index != null && index >= 0 && index < items.length) {
      item = items[index];
      if (event.duration != null && item.duration != event.duration) {
        item = item.copyWith(duration: event.duration);
        queue.add(List.of(items)..[index] = item);
      }
    }
    if (!identical(mediaItem.value, item)) mediaItem.add(item);
    final state = event.processingState;
    final playing =
        player.playing &&
        state != ProcessingState.completed &&
        state != ProcessingState.idle;
    final controls = [
      if (item != null) MediaControl.skipToPrevious,
      if (playing) MediaControl.pause else MediaControl.play,
      if (player.hasNext) MediaControl.skipToNext,
    ];
    playbackState.add(
      PlaybackState(
        controls: controls,
        androidCompactActionIndices: List.generate(
          controls.length,
          (index) => index,
        ),
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        processingState: switch (state) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: playing,
        updatePosition: player.position,
        bufferedPosition: event.bufferedPosition,
        queueIndex: item == null ? null : index,
        speed: player.speed,
        repeatMode: switch (player.loopMode) {
          LoopMode.off => AudioServiceRepeatMode.none,
          LoopMode.one => AudioServiceRepeatMode.one,
          LoopMode.all => AudioServiceRepeatMode.all,
        },
        shuffleMode:
            player.shuffleModeEnabled
                ? AudioServiceShuffleMode.all
                : AudioServiceShuffleMode.none,
      ),
    );
  }

  // play() termina alla pausa o a fine brano. I comandi successivi devono
  // poter cambiare la sorgente mentre la riproduzione è in corso.
  void _play() =>
      unawaited(player.play().catchError((Object e) => _errors.add(e)));

  Future<bool> _command(Future<void> Function() action) {
    final result = _pending.then((_) => action());
    final completed = result.then(
      (_) => true,
      onError: (Object error) {
        _errors.add(error);
        return false;
      },
    );
    _pending = completed;
    return completed;
  }

  Future<void> select(
    List<Song> songs,
    Song song, {
    String from = 'dal Catalogo',
  }) => _command(() async {
    // A download and its catalog entry represent the same track.
    final unique = <String, Song>{};
    for (final candidate in songs) {
      unique.putIfAbsent(candidate.libraryId, () => candidate);
    }
    if (!unique.containsKey(song.libraryId)) return;
    unique[song.libraryId] = song;
    final ordered = unique.values.toList();
    final index = ordered.indexOf(song);
    final entries = _entries;
    if (_origin == from &&
        _index < entries.length &&
        _sameSong(entries[_index].song, song)) {
      await _toggle();
      return;
    }
    if (_origin == from &&
        entries.length == ordered.length &&
        entries.indexed.every((e) => _sameSong(e.$2.song, ordered[e.$1]))) {
      await player.seek(Duration.zero, index: index);
    } else {
      final next = ordered.map(QueueEntry.new).toList();
      await _load(next, index, Duration.zero, from: from);
    }
    _play();
  });

  bool _sameSong(Song a, Song b) =>
      a.id == b.id && a.audio == b.audio && a.updatedAt == b.updatedAt;

  Future<void> _load(
    List<QueueEntry> entries,
    int index,
    Duration position, {
    required String from,
  }) async {
    final next = ConcatenatingAudioSource(
      children: entries.map((entry) => entry.source()).toList(),
    );
    if (from.isEmpty != _origin.isEmpty) {
      await player.setLoopMode(from.isEmpty ? LoopMode.off : LoopMode.all);
    }
    _origin = from;
    _playlist = next;
    try {
      await player.setAudioSource(
        next,
        initialIndex: index,
        initialPosition: position,
        preload: entries.isNotEmpty,
      );
    } catch (_) {
      _playlist = ConcatenatingAudioSource(children: []);
      rethrow;
    }
  }

  // just_audio mutates children before the platform confirms the edit. On
  // failure restore the previous sequence, including the current position.
  Future<void> _edit(Future<void> Function() change) async {
    final before = _entries;
    final index = _index;
    final position = player.position;
    try {
      await change();
    } catch (_) {
      await _load(before, index, position, from: _origin);
      rethrow;
    }
  }

  int _indexWhere(bool Function(QueueEntry) matches) {
    for (var i = 0; i < _playlist.length; i++) {
      if (matches(_entry(i))) return i;
    }
    return -1;
  }

  int _positionOf(QueueEntry entry) =>
      _indexWhere((candidate) => identical(candidate, entry));

  Future<bool> playNext(Song song) async {
    var scheduled = false;
    final success = await _command(() async {
      if (_playlist.length == 0) {
        await _load([QueueEntry(song)], 0, Duration.zero, from: '');
      } else {
        final current = _index;
        final existing = _indexWhere(
          (entry) => entry.song.libraryId == song.libraryId,
        );
        if (existing == current) return;
        if (existing < 0) {
          await _edit(
            () => _playlist.insert(current + 1, QueueEntry(song).source()),
          );
        } else if (existing != current + 1) {
          // Removing an earlier track shifts the current one left by one.
          final target = existing < current ? current : current + 1;
          await _edit(() => _playlist.move(existing, target));
        }
      }
      scheduled = true;
    });
    return success && scheduled;
  }

  Future<void> moveUpcoming(QueueEntry entry, QueueEntry target) =>
      _command(() async {
        final from = _positionOf(entry);
        final to = _positionOf(target);
        if (from <= _index || to <= _index || from == to) {
          return;
        }
        await _edit(() => _playlist.move(from, to));
      });

  Future<void> removeUpcoming(QueueEntry entry) => _command(() async {
    final index = _positionOf(entry);
    if (index > _index) await _edit(() => _playlist.removeAt(index));
  });

  Future<void> playUpcoming(QueueEntry entry) => _command(() async {
    final index = _positionOf(entry);
    if (index <= _index) return;
    await player.seek(Duration.zero, index: index);
    _play();
  });

  Future<void> refreshDownloads(List<Song> downloads) => _command(() async {
    final entries = _entries;
    if (!entries.any((e) => e.song.audio.scheme == 'file')) return;
    final byId = {for (final song in downloads) song.id: song};
    final updated = <QueueEntry>[];
    final current = _index;
    var index = 0;
    var removedCurrent = false;
    for (final (i, entry) in entries.indexed) {
      if (i == current) index = updated.length;
      final song = entry.song;
      final replacement = song.audio.scheme == 'file' ? byId[song.id] : song;
      if (replacement == null) {
        if (i == current) removedCurrent = true;
        continue;
      }
      updated.add(
        _sameSong(song, replacement) ? entry : QueueEntry(replacement),
      );
    }
    if (entries.length == updated.length &&
        entries.indexed.every((e) => identical(e.$2, updated[e.$1]))) {
      return;
    }
    if (updated.isEmpty) {
      await player.stop();
      await _load([], 0, Duration.zero, from: '');
      return;
    }
    final playing = player.playing;
    await _load(
      updated,
      index.clamp(0, updated.length - 1),
      removedCurrent ? Duration.zero : player.position,
      from: _origin,
    );
    if (playing) _play();
  });

  Future<void> _toggle() async {
    if (player.playing) {
      await player.pause();
    } else {
      _play();
    }
  }

  Future<void> toggle() => _command(_toggle);
  @override
  Future<void> play() => _command(() async {
    if (player.processingState == ProcessingState.completed) {
      await player.seek(Duration.zero, index: 0);
    }
    _play();
  });

  @override
  Future<void> pause() => _command(player.pause);

  @override
  Future<void> stop() => _command(player.stop);

  @override
  Future<void> skipToQueueItem(int index) => _command(() async {
    if (index >= 0 && index < _playlist.length) {
      await player.seek(Duration.zero, index: index);
    }
  });

  @override
  Future<void> setSpeed(double speed) => _command(() => player.setSpeed(speed));

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) =>
      _command(() async {
        await player.setLoopMode(switch (repeatMode) {
          AudioServiceRepeatMode.none => LoopMode.off,
          AudioServiceRepeatMode.one => LoopMode.one,
          _ => LoopMode.all,
        });
        _publishEvent(player.playbackEvent);
      });

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) =>
      _command(() async {
        await player.setShuffleModeEnabled(
          shuffleMode != AudioServiceShuffleMode.none,
        );
        _publishEvent(player.playbackEvent);
      });

  @override
  Future<void> skipToNext() => _command(player.seekToNext);
  @override
  Future<void> skipToPrevious() => _command(() async {
    if (player.position >= const Duration(seconds: 3) || !player.hasPrevious) {
      await player.seek(Duration.zero);
      return;
    }
    await player.seekToPrevious();
  });
  @override
  Future<void> seek(Duration position, {String? songId}) => _command(() async {
    if (songId != null) {
      final item = player.sequenceState?.currentSource?.tag;
      if (item is! MediaItem || item.id != songId) return;
    }
    await player.seek(position);
  });

  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _pending;
    await player.dispose();
    await _errors.close();
  }
}
