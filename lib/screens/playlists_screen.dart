import 'package:flutter/material.dart';

import '../data/playlists.dart';
import '../models/playlist.dart';
import '../models/song.dart';
import '../widgets/artwork.dart';
import '../settings/library_view.dart';
import '../widgets/library_grid.dart';
import '../widgets/playlist_cover.dart';
import '../widgets/swipe_remove.dart';
import '../widgets/playlist_dialogs.dart';

class PlaylistsScreen extends StatefulWidget {
  const PlaylistsScreen({
    super.key,
    required this.store,
    required this.library,
    required this.onSelect,
    required this.onSongMenu,
    required this.active,
    required this.snapshot,
    required this.opened,
    required this.onOpen,
    required this.onCreate,
    this.currentId,
  });
  final Playlists store;
  final PlaylistLibrary library;
  final void Function(List<Song>, Song, String) onSelect;
  final ValueChanged<Song> onSongMenu;
  final bool active;
  final AsyncSnapshot<List<Playlist>> snapshot;
  final int? opened;
  final ValueChanged<int?> onOpen;
  final VoidCallback onCreate;
  final String? currentId;

  @override
  State<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends State<PlaylistsScreen> {
  Future<void> _menu(Playlist playlist, String action) async {
    if (action == 'cover') {
      final bytes = await Navigator.push<List<int>>(
        context,
        MaterialPageRoute(
          builder: (_) => PlaylistCoverPicker(widget.library.songs),
        ),
      );
      if (bytes != null && mounted) {
        await editPlaylist(
          context,
          () => widget.store.setCover(playlist.id, bytes),
        );
      }
      return;
    }
    if (action == 'rename') {
      final name = await playlistName(context, initial: playlist.name);
      if (name != null && mounted) {
        await editPlaylist(
          context,
          () => widget.store.rename(playlist.id, name),
        );
      }
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Eliminare la playlist?'),
            content: Text(playlist.name),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Annulla'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Elimina'),
              ),
            ],
          ),
    );
    if (confirmed == true && mounted) {
      await editPlaylist(context, () => widget.store.delete(playlist.id));
    }
  }

  Future<void> _pick(Playlist playlist) async {
    final songs = await Navigator.push<List<Song>>(
      context,
      MaterialPageRoute(
        builder:
            (_) =>
                PlaylistSongPicker(playlist: playlist, library: widget.library),
      ),
    );
    if (songs != null && mounted) {
      await editPlaylist(
        context,
        () => widget.store.add(playlist.id, songs, widget.library),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.snapshot;
    final layout = LibraryLayout.of(context);
    final grid = layout?.view == LibraryView.grid;
    final playlists = snapshot.data ?? [];
    final playlist = playlists.where((p) => p.id == widget.opened).firstOrNull;
    if (playlist != null) {
      return PopScope(
        canPop: !widget.active,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && widget.active) widget.onOpen(null);
        },
        child: Scaffold(
          appBar: AppBar(
            leading: BackButton(onPressed: () => widget.onOpen(null)),
            title: Text(
              playlist.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              if (layout?.view != null) const ViewSwitch(),
              IconButton(
                tooltip: 'Aggiungi brani',
                icon: const Icon(Icons.playlist_add),
                onPressed: () => _pick(playlist),
              ),
            ],
          ),
          body:
              playlist.entries.isEmpty
                  ? Center(
                    child: OutlinedButton.icon(
                      onPressed: () => _pick(playlist),
                      icon: const Icon(Icons.add),
                      label: const Text('Aggiungi i primi brani'),
                    ),
                  )
                  : _tracks(playlist),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Playlist'),
        actions: [
          if (layout?.view != null) const ViewSwitch(),
          IconButton(
            tooltip: 'Nuova playlist',
            icon: const Icon(Icons.add),
            onPressed: widget.onCreate,
          ),
        ],
      ),
      body:
          snapshot.hasError
              ? const Center(child: Text('Playlist non disponibili'))
              : !snapshot.hasData
              ? const Center(child: CircularProgressIndicator())
              : playlists.isEmpty
              ? Center(
                child: OutlinedButton.icon(
                  onPressed: widget.onCreate,
                  icon: const Icon(Icons.playlist_add),
                  label: const Text('Crea la prima playlist'),
                ),
              )
              : grid
              ? LibraryGrid(
                count: playlists.length,
                builder: (_, i, size) => _playlist(playlists[i], size: size),
              )
              : ListView.builder(
                itemCount: playlists.length,
                itemBuilder: (_, i) => _playlist(playlists[i]),
              ),
    );
  }

  Widget _playlist(Playlist p, {double? size}) {
    final subtitle =
        p.entries.length == 1 ? '1 brano' : '${p.entries.length} brani';
    void open() => widget.onOpen(p.id);
    final options = PopupMenuButton<String>(
      tooltip: 'Opzioni playlist',
      onSelected: (action) => _menu(p, action),
      itemBuilder:
          (_) => [
            const PopupMenuItem(
              value: 'cover',
              child: Text('Scegli copertina'),
            ),
            if (!p.isFavorites)
              const PopupMenuItem(value: 'rename', child: Text('Rinomina')),
            if (!p.isFavorites)
              const PopupMenuItem(value: 'delete', child: Text('Elimina')),
          ],
    );
    if (size != null) {
      return LibraryCard(
        cover: PlaylistCover(p, size: size),
        title: p.name,
        subtitle: subtitle,
        onTap: open,
        trailing: options,
      );
    }
    return ListTile(
      leading: PlaylistCover(p),
      title: Text(p.name),
      subtitle: Text(subtitle),
      onTap: open,
      trailing: options,
    );
  }

  Widget _tracks(Playlist playlist) {
    final entries = playlist.entries;
    final library = widget.library;
    final queue =
        entries.map((e) => library.find(e.songId)).whereType<Song>().toList();
    void move(int from, int to) {
      final before = to == entries.length ? null : entries[to].songId;
      editPlaylist(
        context,
        () => widget.store.move(playlist.id, entries[from].songId, before),
      );
    }

    if (LibraryLayout.of(context)?.view == LibraryView.grid) {
      return LibraryGrid(
        count: entries.length,
        builder: (_, i, size) {
          final entry = entries[i];
          final song = library.find(entry.songId);
          return SwipeRemove(
            key: ValueKey(entry.songId),
            label: 'Rimuovi dalla playlist',
            onRemove:
                () => editPlaylist(
                  context,
                  () => widget.store.remove(playlist.id, entry.songId),
                ),
            child: DragTarget<PlaylistEntry>(
              onWillAcceptWithDetails:
                  (d) => d.data != entry && entries.contains(d.data),
              onAcceptWithDetails: (d) {
                final from = entries.indexOf(d.data);
                if (from >= 0) move(from, i > from ? i + 1 : i);
              },
              builder:
                  (_, candidates, __) => LibraryCard(
                    cover: Artwork(song?.cover, size: size),
                    title: song?.title ?? entry.title,
                    subtitle:
                        song?.artist ?? '${entry.artist} · Non disponibile',
                    selected:
                        candidates.isNotEmpty ||
                        song != null && song.id == widget.currentId,
                    onTap:
                        song == null
                            ? null
                            : () => widget.onSelect(queue, song, playlist.name),
                    onMenu: song == null ? null : () => widget.onSongMenu(song),
                    trailing:
                        song == null
                            ? const SizedBox.shrink()
                            : IconButton(
                              tooltip: 'Opzioni brano',
                              icon: const Icon(Icons.more_horiz),
                              onPressed: () => widget.onSongMenu(song),
                            ),
                    overlay: Draggable<PlaylistEntry>(
                      data: entry,
                      feedback: Material(
                        color: Colors.transparent,
                        elevation: 5,
                        child: Artwork(song?.cover, size: 72),
                      ),
                      child: const Tooltip(
                        message: 'Trascina per riordinare',
                        child: Material(
                          shape: CircleBorder(),
                          color: Colors.black54,
                          child: SizedBox.square(
                            dimension: 44,
                            child: Icon(
                              Icons.menu,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
            ),
          );
        },
      );
    }
    return ReorderableListView.builder(
      itemCount: entries.length,
      buildDefaultDragHandles: false,
      onReorder: move,
      itemBuilder: (_, i) {
        final entry = entries[i];
        final song = library.find(entry.songId);
        return SwipeRemove(
          key: ValueKey(entry.songId),
          label: 'Rimuovi dalla playlist',
          onRemove:
              () => editPlaylist(
                context,
                () => widget.store.remove(playlist.id, entry.songId),
              ),
          child: ListTile(
            leading: Artwork(song?.cover),
            title: Text(song?.title ?? entry.title),
            subtitle: Text(song?.artist ?? '${entry.artist} · Non disponibile'),
            selected: song != null && song.id == widget.currentId,
            onTap:
                song == null
                    ? null
                    : () => widget.onSelect(queue, song, playlist.name),
            onLongPress: song == null ? null : () => widget.onSongMenu(song),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (song != null)
                  IconButton(
                    tooltip: 'Opzioni brano',
                    icon: const Icon(Icons.more_vert),
                    onPressed: () => widget.onSongMenu(song),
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
}
