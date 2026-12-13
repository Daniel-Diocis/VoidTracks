import 'package:flutter/material.dart';

import '../models/playlist.dart';
import 'playlist_cover.dart';

class LibrarySidebar extends StatelessWidget {
  const LibrarySidebar({
    super.key,
    required this.extended,
    required this.tab,
    required this.opened,
    required this.playlists,
    required this.onTab,
    required this.onPlaylist,
    required this.onSettings,
    required this.onCreate,
  });

  final bool extended;
  final int tab;
  final int? opened;
  final List<Playlist> playlists;
  final ValueChanged<int> onTab;
  final ValueChanged<int?> onPlaylist;
  final VoidCallback onSettings;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget item(
      Widget icon,
      String label,
      VoidCallback action, {
      bool active = false,
    }) {
      final ink = active ? colors.primary : colors.onSurfaceVariant;
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Tooltip(
          message: label,
          child: Material(
            color:
                active
                    ? colors.primary.withValues(alpha: .14)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.antiAlias,
            child: Semantics(
              selected: active,
              button: true,
              label: extended ? null : label,
              child: InkWell(
                onTap: action,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: extended ? 12 : 0),
                  height: 46,
                  child: Row(
                    mainAxisAlignment:
                        extended
                            ? MainAxisAlignment.start
                            : MainAxisAlignment.center,
                    children: [
                      IconTheme(
                        data: IconThemeData(color: ink, size: 22),
                        child: icon,
                      ),
                      if (extended) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ink,
                              fontWeight:
                                  active ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: extended ? 206 : 74,
      child: Material(
        color: colors.surfaceContainerLow,
        child: SafeArea(
          right: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    primary: false,
                    padding: const EdgeInsets.only(top: 18),
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.asset(
                              'assets/images/icon.png',
                              width: 32,
                              height: 32,
                              cacheWidth: 96,
                            ),
                          ),
                          if (extended) ...[
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                'VoidTracks',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(
                                  context,
                                ).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: -.8,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 24),
                      item(
                        const Icon(Icons.cloud_outlined),
                        'Catalogo',
                        () => onTab(0),
                        active: tab == 0,
                      ),
                      item(
                        const Icon(Icons.download_outlined),
                        'Download',
                        () => onTab(1),
                        active: tab == 1,
                      ),
                      item(
                        const Icon(Icons.favorite_outline),
                        'Brani preferiti',
                        () => onPlaylist(Playlist.favoritesId),
                        active: tab == 2 && opened == Playlist.favoritesId,
                      ),
                      const Divider(height: 26),
                      item(
                        const Icon(Icons.queue_music),
                        'Playlist',
                        () => onPlaylist(null),
                        active: tab == 2 && opened == null,
                      ),
                      item(const Icon(Icons.add), 'Nuova playlist', onCreate),
                      for (final p in playlists)
                        if (!p.isFavorites)
                          item(
                            PlaylistCover(p, size: 28),
                            p.name,
                            () => onPlaylist(p.id),
                            active: tab == 2 && opened == p.id,
                          ),
                    ],
                  ),
                ),
                item(
                  const Icon(Icons.settings_outlined),
                  'Impostazioni',
                  onSettings,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
