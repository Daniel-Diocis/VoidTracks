import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

import '../models/song.dart';

/// Each occurrence has its own tag, even when a song is queued twice.
class QueueEntry extends MediaItem {
  QueueEntry(this.song, {this.manual = false})
    : super(
        id: song.id,
        title: song.title,
        artist: song.artist,
        album: song.album,
        artUri: song.cover,
      );

  final Song song;
  final bool manual;

  AudioSource source() => AudioSource.uri(song.audio, tag: this);
}
