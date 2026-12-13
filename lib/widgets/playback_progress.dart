import 'package:flutter/material.dart';
import '../playback/playback.dart';

class PlaybackProgress extends StatefulWidget {
  const PlaybackProgress({
    super.key,
    required this.playback,
    required this.songId,
    this.inline = false,
  });
  final bool inline;
  final Playback playback;
  final String songId;

  @override
  State<PlaybackProgress> createState() => _PlaybackProgressState();
}

class _PlaybackProgressState extends State<PlaybackProgress> {
  Duration? _preview;
  int _gesture = 0;

  void _previewPosition(double ms) =>
      setState(() => _preview = Duration(milliseconds: ms.round()));

  Future<void> _commitPosition(double ms) async {
    final gesture = _gesture;
    final target = Duration(milliseconds: ms.round());
    setState(() => _preview = target);
    try {
      await widget.playback.seek(target, songId: widget.songId);
    } finally {
      if (mounted && gesture == _gesture) setState(() => _preview = null);
    }
  }

  String _time(Duration value) =>
      '${value.inMinutes}:${value.inSeconds.remainder(60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => StreamBuilder<Duration?>(
    stream: widget.playback.player.durationStream,
    initialData: widget.playback.player.duration,
    builder: (_, total) {
      final duration = total.data ?? Duration.zero;
      return StreamBuilder<Duration>(
        stream: widget.playback.player.positionStream,
        builder: (_, __) {
          final ms = (_preview ?? widget.playback.player.position)
              .inMilliseconds
              .clamp(0, duration.inMilliseconds);
          final slider = Slider(
            max: duration.inMilliseconds.toDouble(),
            value: ms.toDouble(),
            activeColor: widget.inline ? null : Colors.white,
            inactiveColor: widget.inline ? null : Colors.white30,
            onChangeStart: (_) => _gesture++,
            onChanged: duration == Duration.zero ? null : _previewPosition,
            onChangeEnd: duration == Duration.zero ? null : _commitPosition,
          );
          if (widget.inline) {
            return DefaultTextStyle(
              style: Theme.of(context).textTheme.bodySmall!,
              child: Row(
                children: [
                  Text(_time(Duration(milliseconds: ms))),
                  Expanded(child: slider),
                  Text(_time(duration)),
                ],
              ),
            );
          }
          return Column(
            children: [
              slider,
              DefaultTextStyle(
                style: Theme.of(
                  context,
                ).textTheme.labelMedium!.copyWith(color: Colors.white),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_time(Duration(milliseconds: ms))),
                    Text(_time(duration)),
                  ],
                ),
              ),
            ],
          );
        },
      );
    },
  );
}
