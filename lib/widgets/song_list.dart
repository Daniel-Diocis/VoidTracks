import 'package:flutter/material.dart';

import '../models/song.dart';
import '../settings/library_view.dart';
import 'artwork.dart';
import 'library_grid.dart';
import 'swipe_remove.dart';

class SongList extends StatefulWidget {
  const SongList({
    super.key,
    required this.songs,
    required this.emptyMessage,
    required this.onSelect,
    required this.onSongMenu,
    this.onRemoveDownload,
    this.currentId,
  });
  final List<Song> songs;
  final String emptyMessage;
  final String? currentId;
  final void Function(List<Song>, Song) onSelect;
  final ValueChanged<Song> onSongMenu;
  final Future<void> Function(Song)? onRemoveDownload;

  @override
  State<SongList> createState() => _SongListState();
}

enum _Order {
  original('Ordine originale'),
  artist('Artista'),
  title('Titolo'),
  album('Album');

  const _Order(this.label);
  final String label;
}

class _SongListState extends State<SongList> {
  _Order _order = _Order.original;
  List<Song> _orderedSongs(LibraryView? view) {
    if (view == null || _order == _Order.original) return widget.songs;
    return List.of(widget.songs)..sort((a, b) {
      final cmp = switch (_order) {
        _Order.album => a.album.toLowerCase().compareTo(b.album.toLowerCase()),
        _Order.title => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        _ => 0,
      };
      return cmp == 0 ? Song.compare(a, b) : cmp;
    });
  }

  String _query = '';

  @override
  Widget build(BuildContext context) {
    final view = LibraryLayout.of(context)?.view;
    final queue = _orderedSongs(view);
    final visible =
        _query.isEmpty ? queue : queue.where((s) => s.matches(_query)).toList();
    if (widget.songs.isEmpty && view == null) {
      return Center(
        child: Text(widget.emptyMessage, textAlign: TextAlign.center),
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'Cerca per titolo, artista o album',
                    filled: view != null,
                    isDense: view != null,
                    border:
                        view == null
                            ? null
                            : OutlineInputBorder(
                              borderSide: BorderSide.none,
                              borderRadius: BorderRadius.circular(12),
                            ),
                  ),
                  onChanged:
                      (text) =>
                          setState(() => _query = text.trim().toLowerCase()),
                ),
              ),
              if (view != null) ...[
                const SizedBox(width: 8),
                PopupMenuButton<_Order>(
                  tooltip: 'Ordina per',
                  icon: const Icon(Icons.sort),
                  initialValue: _order,
                  onSelected: (order) => setState(() => _order = order),
                  itemBuilder:
                      (_) => [
                        for (final order in _Order.values)
                          CheckedPopupMenuItem(
                            value: order,
                            checked: order == _order,
                            child: Text(order.label),
                          ),
                      ],
                ),
                const ViewSwitch(),
              ],
            ],
          ),
        ),
        if (view == LibraryView.list && visible.isNotEmpty)
          const _ColumnLabels(),
        Expanded(
          child:
              visible.isEmpty
                  ? Center(
                    child: Text(
                      widget.songs.isEmpty
                          ? widget.emptyMessage
                          : 'Nessun risultato',
                    ),
                  )
                  : view == LibraryView.grid
                  ? LibraryGrid(
                    count: visible.length,
                    builder:
                        (_, i, size) => _item(queue, visible[i], size: size),
                  )
                  : ListView.builder(
                    itemCount: visible.length,
                    itemBuilder:
                        (_, i) =>
                            _item(queue, visible[i], desktop: view != null),
                  ),
        ),
      ],
    );
  }

  Widget _item(
    List<Song> queue,
    Song song, {
    double? size,
    bool desktop = false,
  }) {
    final selected = widget.currentId == song.id;
    void play() => widget.onSelect(queue, song);
    void menu() => widget.onSongMenu(song);
    final options = IconButton(
      tooltip: 'Opzioni brano',
      icon: Icon(desktop || size != null ? Icons.more_horiz : Icons.more_vert),
      onPressed: menu,
    );
    final Widget tile;
    if (size != null) {
      tile = LibraryCard(
        cover: Artwork(song.cover, size: size),
        title: song.title,
        subtitle: song.artist,
        selected: selected,
        onTap: play,
        onMenu: menu,
        trailing: options,
      );
    } else if (desktop) {
      tile = _SongRow(
        song: song,
        selected: selected,
        onTap: play,
        onMenu: menu,
        options: options,
      );
    } else {
      tile = ListTile(
        selected: selected,
        leading: Artwork(song.cover),
        title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          song.artist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        onLongPress: menu,
        onTap: play,
        trailing: options,
      );
    }
    final remove = widget.onRemoveDownload;
    final key = ValueKey(song.id);
    return remove == null
        ? KeyedSubtree(key: key, child: tile)
        : SwipeRemove(
          key: key,
          label: 'Rimuovi download',
          onRemove: () => remove(song),
          child: tile,
        );
  }
}

class _ColumnLabels extends StatelessWidget {
  const _ColumnLabels();
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: LayoutBuilder(
        builder: (_, box) {
          if (box.maxWidth < 490) return const SizedBox.shrink();
          final actionWidth =
              theme.platform == TargetPlatform.macOS ? 80.0 : 96.0;
          return DefaultTextStyle(
            style: theme.textTheme.labelMedium!.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(10, 4, actionWidth + 2, 4),
                  child: Row(
                    children: [
                      SizedBox(width: box.maxWidth >= 500 ? 84 : 54),
                      const Expanded(flex: 3, child: Text('Titolo')),
                      if (box.maxWidth >= 690)
                        const Expanded(flex: 2, child: Text('Artista')),
                      const Expanded(
                        flex: 2,
                        child: Padding(
                          padding: EdgeInsets.only(left: 12),
                          child: Text('Album'),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SongRow extends StatelessWidget {
  const _SongRow({
    required this.song,
    required this.selected,
    required this.onTap,
    required this.onMenu,
    required this.options,
  });
  final Song song;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onMenu;
  final Widget options;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget text(String value, {bool title = false}) => Text(
      value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color:
            title
                ? selected
                    ? colors.primary
                    : colors.onSurface
                : colors.onSurfaceVariant,
        fontWeight: title ? FontWeight.w600 : FontWeight.normal,
        fontSize: title ? 14 : 13,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
      child: Material(
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        color:
            selected
                ? colors.primary.withValues(alpha: .13)
                : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onMenu,
          onSecondaryTap: onMenu,
          child: LayoutBuilder(
            builder: (_, box) {
              final separate = box.maxWidth >= 690;
              return Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 2, 8),
                child: Row(
                  children: [
                    if (box.maxWidth >= 500)
                      SizedBox(
                        width: 30,
                        child:
                            selected
                                ? Icon(
                                  Icons.graphic_eq,
                                  size: 19,
                                  color: colors.primary,
                                )
                                : null,
                      ),
                    Artwork(song.cover, size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          text(song.title, title: true),
                          if (!separate) text(song.artist),
                        ],
                      ),
                    ),
                    if (separate) Expanded(flex: 2, child: text(song.artist)),
                    if (box.maxWidth >= 490)
                      Expanded(
                        flex: 2,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: text(song.album),
                        ),
                      ),
                    if (box.maxWidth >= 340) FavoriteButton(song),
                    options,
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
