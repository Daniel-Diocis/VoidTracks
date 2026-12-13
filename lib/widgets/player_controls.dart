import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../playback/playback.dart';
import 'artwork.dart';
import 'playback_queue.dart';

class CurrentItem extends StatelessWidget {
  const CurrentItem(this.playback, this.builder, {super.key});
  final Playback playback;
  final Widget Function(MediaItem?) builder;

  @override
  Widget build(BuildContext context) => StreamBuilder<SequenceState?>(
    stream: playback.player.sequenceStateStream,
    initialData: playback.player.sequenceState,
    builder:
        (_, snapshot) =>
            builder(snapshot.data?.currentSource?.tag as MediaItem?),
  );
}

class PlayerButtons extends StatelessWidget {
  const PlayerButtons(
    this.playback, {
    super.key,
    this.expanded = false,
    this.desktop = false,
  });
  final bool desktop;
  final bool expanded;
  final Playback playback;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        iconSize: expanded ? 32 : null,
        tooltip: 'Ricomincia o torna al brano precedente',
        icon: const Icon(Icons.skip_previous),
        onPressed: playback.skipToPrevious,
      ),
      StreamBuilder<bool>(
        stream: playback.player.playingStream,
        initialData: playback.player.playing,
        builder: (_, state) {
          final playing = state.data == true;
          final tooltip = playing ? 'Pausa' : 'Riproduci';
          final icon = Icon(
            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
          );
          if (desktop) {
            return IconButton.filled(
              tooltip: tooltip,
              icon: icon,
              onPressed: playback.toggle,
            );
          }
          if (expanded) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: IconButton.filled(
                tooltip: tooltip,
                icon: icon,
                iconSize: 34,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  fixedSize: const Size.square(64),
                ),
                onPressed: playback.toggle,
              ),
            );
          }
          return IconButton(
            tooltip: tooltip,
            icon: icon,
            onPressed: playback.toggle,
          );
        },
      ),
      IconButton(
        iconSize: expanded ? 32 : null,
        tooltip: 'Successivo',
        icon: const Icon(Icons.skip_next),
        onPressed: playback.skipToNext,
      ),
    ],
  );
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer(this.playback, {super.key, required this.onOpen});
  final Playback playback;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final ink = dark ? colors.onSurface : colors.onInverseSurface;
    return CurrentItem(playback, (item) {
      if (item == null) return const SizedBox.shrink();
      return SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Material(
            color:
                dark ? colors.surfaceContainerHighest : colors.inverseSurface,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsetsDirectional.only(
                start: 12,
                end: 4,
              ),
              horizontalTitleGap: 10,
              textColor: ink,
              onTap: onOpen,
              leading: Artwork(item.artUri),
              title: Text(
                item.title,
                style: const TextStyle(fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                item.artist ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButtonTheme(
                data: IconButtonThemeData(
                  style: IconButton.styleFrom(foregroundColor: ink),
                ),
                child: LayoutBuilder(
                  builder:
                      (context, space) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PlayerButtons(playback),
                          if (space.maxWidth >= 400 &&
                              QueueButton.useSidePanel(context))
                            QueueButton(playback),
                        ],
                      ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}
