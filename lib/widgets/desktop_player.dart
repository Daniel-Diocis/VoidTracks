import 'package:flutter/material.dart';

import '../playback/playback.dart';
import '../playback/queue_entry.dart';
import '../settings/library_view.dart';
import 'artwork.dart';
import 'playback_progress.dart';
import 'player_controls.dart';

class DesktopPlayer extends StatelessWidget {
  const DesktopPlayer(
    this.playback, {
    super.key,
    required this.onOpen,
    required this.onQueue,
    required this.queueOpen,
  });
  final Playback playback;
  final VoidCallback onOpen;
  final VoidCallback onQueue;
  final bool queueOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CurrentItem(playback, (item) {
      if (item == null) return const SizedBox.shrink();
      return Material(
        color: theme.colorScheme.surfaceContainer,
        child: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (_, box) {
              final wide = box.maxWidth >= 790;
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: onOpen,
                              child: Row(
                                children: [
                                  Artwork(item.artUri, size: wide ? 54 : 42),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.titleSmall,
                                        ),
                                        Text(
                                          item.artist ?? '',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (wide && item is QueueEntry)
                            FavoriteButton(item.song),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: wide ? 4 : 5,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PlayerButtons(playback, desktop: true),
                            SliderTheme(
                              data: const SliderThemeData(
                                trackHeight: 3,
                                thumbShape: RoundSliderThumbShape(
                                  enabledThumbRadius: 5,
                                ),
                                overlayShape: RoundSliderOverlayShape(
                                  overlayRadius: 12,
                                ),
                              ),
                              child: PlaybackProgress(
                                key: ValueKey(item.id),
                                playback: playback,
                                songId: item.id,
                                inline: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      flex: wide ? 3 : 2,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (wide) Flexible(child: _Volume(playback)),
                          IconButton(
                            tooltip: queueOpen ? 'Chiudi coda' : 'Apri coda',
                            icon: const Icon(Icons.queue_music_rounded),
                            color: queueOpen ? theme.colorScheme.primary : null,
                            onPressed: onQueue,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
    });
  }
}

class _Volume extends StatefulWidget {
  const _Volume(this.playback);
  final Playback playback;

  @override
  State<_Volume> createState() => _VolumeState();
}

class _VolumeState extends State<_Volume> {
  double _last = 1;
  @override
  Widget build(BuildContext context) {
    final player = widget.playback.player;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 175, maxHeight: 48),
      child: StreamBuilder<double>(
        stream: player.volumeStream,
        initialData: player.volume,
        builder: (_, snapshot) {
          final volume = (snapshot.data ?? 1.0).clamp(0.0, 1.0);
          return Row(
            children: [
              IconButton(
                tooltip: volume == 0 ? 'Riattiva audio' : 'Silenzia',
                icon: Icon(
                  volume == 0
                      ? Icons.volume_off_outlined
                      : Icons.volume_up_outlined,
                ),
                onPressed: () {
                  if (volume > 0) _last = volume;
                  player.setVolume(volume == 0 ? _last : 0);
                },
              ),
              Expanded(
                child: Slider(
                  value: volume,
                  onChanged: (v) {
                    if (v > 0) _last = v;
                    player.setVolume(v);
                  },
                  semanticFormatterCallback:
                      (v) => 'Volume ${(v * 100).round()}%',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
