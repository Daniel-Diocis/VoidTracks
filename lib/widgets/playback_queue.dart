import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../playback/playback.dart';
import '../playback/queue_entry.dart';
import 'artwork.dart';
import 'swipe_remove.dart';

class QueueButton extends StatelessWidget {
  const QueueButton(this.playback, {super.key, this.color});
  final Playback playback;
  final Color? color;

  static bool useSidePanel(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 600 ||
      Theme.of(context).platform == TargetPlatform.macOS;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: const Icon(Icons.queue_music_rounded),
    color: color,
    tooltip: 'Apri coda',
    onPressed: () => show(context, playback),
  );

  static void show(BuildContext context, Playback playback) {
    final panel = QueuePanel(playback);
    if (useSidePanel(context)) {
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel:
            MaterialLocalizations.of(context).modalBarrierDismissLabel,
        transitionDuration: const Duration(milliseconds: 220),
        transitionBuilder:
            (_, animation, __, child) => SlideTransition(
              position: Tween(
                begin: const Offset(1, 0),
                end: Offset.zero,
              ).animate(
                animation.drive(CurveTween(curve: Curves.easeOutCubic)),
              ),
              child: child,
            ),
        pageBuilder:
            (_, __, ___) => Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: 400,
                child: Material(child: SafeArea(child: panel)),
              ),
            ),
      );
    } else {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder:
            (_) => FractionallySizedBox(
              heightFactor: .84,
              child: SafeArea(top: false, child: panel),
            ),
      );
    }
  }
}

class QueuePanel extends StatelessWidget {
  const QueuePanel(this.playback, {super.key, this.onClose});
  final VoidCallback? onClose;
  final Playback playback;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 6, 8, 6),
          child: Row(
            children: [
              Expanded(
                child: Text('Coda', style: theme.textTheme.headlineSmall),
              ),
              CloseButton(onPressed: onClose),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<SequenceState?>(
            stream: playback.player.sequenceStateStream,
            initialData: playback.player.sequenceState,
            builder: (_, snapshot) {
              final state = snapshot.data;
              if (state == null || state.currentSource == null) {
                return const Center(child: Text('La coda è vuota'));
              }
              final current = state.currentSource!.tag as QueueEntry;
              final upcoming =
                  state.sequence
                      .skip(state.currentIndex + 1)
                      .map((source) => source.tag as QueueEntry)
                      .toList();
              return CustomScrollView(
                primary: false,
                slivers: [
                  if (onClose != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                        child: Column(
                          children: [
                            Artwork(
                              current.artUri,
                              size: (MediaQuery.sizeOf(context).height * .21)
                                  .clamp(110.0, 210.0),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              current.title,
                              style: theme.textTheme.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              current.song.artist,
                              style: theme.textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    SliverToBoxAdapter(
                      child: ColoredBox(
                        color: theme.colorScheme.secondaryContainer,
                        child: ListTile(
                          contentPadding: const EdgeInsets.fromLTRB(
                            20,
                            8,
                            12,
                            8,
                          ),
                          leading: Artwork(current.artUri, size: 52),
                          title: Text(
                            'In riproduzione',
                            style: theme.textTheme.labelMedium,
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                current.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium,
                              ),
                              Text(
                                current.song.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                          trailing: StreamBuilder<bool>(
                            stream: playback.player.playingStream,
                            initialData: playback.player.playing,
                            builder: (_, snapshot) {
                              final playing = snapshot.data == true;
                              return IconButton.filled(
                                tooltip: playing ? 'Pausa' : 'Riproduci',
                                onPressed: playback.toggle,
                                icon: Icon(
                                  playing
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  if (upcoming.isNotEmpty) ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
                        child: Text(
                          'A seguire',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                    ),
                    _tracks(context, upcoming),
                  ] else
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: Text('Nessun altro brano in coda'),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _tracks(BuildContext context, List<QueueEntry> entries) =>
      SliverReorderableList(
        itemCount: entries.length,
        // The dragged ListTile leaves the panel's Material for the overlay.
        proxyDecorator:
            (child, index, animation) => Material(
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              elevation: 4,
              borderRadius: BorderRadius.circular(12),
              child: child,
            ),
        onReorder: (from, to) {
          if (to > from) to--;
          playback.moveUpcoming(entries[from], entries[to]);
        },
        itemBuilder: (_, i) {
          final entry = entries[i];
          return SwipeRemove(
            key: ObjectKey(entry),
            label: 'Rimuovi dalla coda',
            onRemove: () => playback.removeUpcoming(entry),
            child: ListTile(
              contentPadding: const EdgeInsetsDirectional.only(
                start: 20,
                end: 6,
              ),
              leading: Artwork(entry.artUri, size: 44),
              title: Text(
                entry.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                entry.song.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => playback.playUpcoming(entry),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (Theme.of(context).platform == TargetPlatform.macOS)
                    IconButton(
                      tooltip: 'Rimuovi dalla coda',
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () => playback.removeUpcoming(entry),
                    ),
                  ReorderableDragStartListener(
                    index: i,
                    child: const Tooltip(
                      message: 'Trascina per riordinare',
                      child: SizedBox.square(
                        dimension: 48,
                        child: Icon(Icons.menu),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
}
