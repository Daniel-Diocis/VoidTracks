import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

import '../models/song.dart';

/// Stable tag for a track while its position in the session changes.
class QueueEntry extends MediaItem {
  QueueEntry(this.song)
    : super(
        id: song.id,
        title: song.title,
        artist: song.artist,
        album: song.album,
        artUri: song.cover,
      );

  final Song song;

  AudioSource source() => AudioSource.uri(song.audio, tag: this);
}
