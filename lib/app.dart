import 'dart:async';

import 'package:flutter/material.dart';

import 'data/catalog.dart';
import 'data/downloads.dart';
import 'data/playlists.dart';
import 'models/song.dart';
import 'models/playlist.dart';
import 'settings/library_view.dart';
import 'widgets/desktop_player.dart';
import 'widgets/library_sidebar.dart';
import 'widgets/playback_queue.dart';
import 'widgets/playlist_dialogs.dart';
import 'screens/playlists_screen.dart';
import 'widgets/song_menu.dart';
import 'playback/playback.dart';
import 'screens/catalog_screen.dart';
import 'screens/downloads_screen.dart';
import 'screens/now_playing_screen.dart';
import 'screens/settings_screen.dart';
import 'settings/theme_preference.dart';
import 'widgets/player_controls.dart';

class VoidTracksApp extends StatefulWidget {
  const VoidTracksApp({
    super.key,
    required this.catalog,
    required this.playlists,
    required this.downloads,
    required this.playback,
    required this.themePreference,
    required this.viewPreference,
  });
  final Catalog catalog;
  final Playlists playlists;
  final Downloads downloads;
  final Playback playback;
  final ThemePreference themePreference;
  final LibraryViewPreference viewPreference;

  @override
  State<VoidTracksApp> createState() => _VoidTracksAppState();
}

class _VoidTracksAppState extends State<VoidTracksApp> {
  int _tab = 0;
  int? _opened;
  bool _queueOpen = false;
  late final _playlists = widget.playlists.watch();
  List<Song> _catalog = [];
  late PlaylistLibrary _library;
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late final StreamSubscription<Object> _errors;

  @override
  void initState() {
    super.initState();
    _library = PlaylistLibrary(_catalog, widget.downloads.playableSongs);
    widget.downloads.addListener(_downloadsChanged);
    _errors = widget.playback.errors.listen((error) {
      debugPrint('Riproduzione: $error');
      _messenger.currentState?.showSnackBar(
        const SnackBar(content: Text('Impossibile riprodurre il brano.')),
      );
    });
  }

  void _downloadsChanged() {
    setState(
      () =>
          _library = PlaylistLibrary(_catalog, widget.downloads.playableSongs),
    );
    widget.playback.refreshDownloads(widget.downloads.songs);
  }

  Future<List<Song>> _loadCatalog() async {
    final songs = await widget.catalog.load();
    if (mounted) {
      setState(() {
        _catalog = songs;
        _library = PlaylistLibrary(songs, widget.downloads.playableSongs);
      });
    }
    return songs;
  }

  void _songMenu(BuildContext context, Song song) {
    final cloud =
        song.audio.scheme == 'file'
            ? _catalog.where((s) => s.id == song.libraryId).firstOrNull
            : song;
    showSongMenu(
      context,
      song,
      playlists: widget.playlists,
      library: _library,
      downloads: widget.downloads,
      cloudSong: cloud,
      playback: widget.playback,
    );
  }

  @override
  void dispose() {
    widget.downloads.removeListener(_downloadsChanged);
    _errors.cancel();
    widget.playback.dispose();
    widget.themePreference.dispose();
    widget.viewPreference.dispose();
    widget.downloads.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: widget.themePreference,
      builder:
          (_, mode, home) => MaterialApp(
            theme: appTheme(Brightness.light),
            darkTheme: appTheme(Brightness.dark),
            themeMode: mode,
            title: 'VoidTracks',
            scaffoldMessengerKey: _messenger,
            home: home,
          ),
      child: ValueListenableBuilder<LibraryView?>(
        valueListenable: widget.viewPreference,
        builder:
            (context, _, __) => StreamBuilder<List<Playlist>>(
              stream: _playlists,
              builder: (context, snapshot) => _home(context, snapshot),
            ),
      ),
    );
  }

  void _openPlaylist(int? id) => setState(() {
    _opened = id;
    _tab = 2;
  });

  Future<void> _createPlaylist(BuildContext context) async {
    final name = await playlistName(context);
    if (name == null || !context.mounted) return;
    await editPlaylist(context, () async {
      final id = await widget.playlists.create(name);
      if (mounted) _openPlaylist(id);
    });
  }

  Future<void> _selectView(LibraryView view) async {
    try {
      await widget.viewPreference.select(view);
    } catch (_) {
      _messenger.currentState?.showSnackBar(
        const SnackBar(content: Text('Impossibile salvare la vista.')),
      );
    }
  }

  Widget _home(BuildContext context, AsyncSnapshot<List<Playlist>> snapshot) {
    final playback = widget.playback;
    final size = MediaQuery.sizeOf(context);
    final platform = Theme.of(context).platform;
    final view = widget.viewPreference.resolve(platform, size);
    final sidebar = view != null && size.width >= 600 && size.height >= 380;
    final dock = sidebar && size.width >= 760;
    final playlists = snapshot.data ?? const <Playlist>[];
    final favorites = playlists.where((p) => p.isFavorites).firstOrNull;
    final favoriteIds = {
      for (final e in favorites?.entries ?? const <PlaylistEntry>[])
        _library.canonicalId(e.songId),
    };

    void settings() => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SettingsScreen(widget.themePreference)),
    );
    void tab(int i) => setState(() => _tab = i);
    void menu(Song song) => _songMenu(context, song);
    void open() => NowPlayingScreen.show(
      context,
      playback,
      onSongMenu: (id) {
        final song = playback.queuedSong(id) ?? _library.find(id);
        if (song != null) menu(song);
      },
    );
    void toggleQueue() => setState(() => _queueOpen = !_queueOpen);

    return LibraryLayout(
      view: view,
      sidebar: sidebar,
      onSelect: _selectView,
      favorites: favoriteIds,
      onFavorite:
          (song) => editPlaylist(
            context,
            () => widget.playlists.setFavorite(
              song,
              _library,
              selected: !favoriteIds.contains(song.libraryId),
            ),
          ),
      child: Scaffold(
        body: Row(
          children: [
            if (sidebar)
              LibrarySidebar(
                extended:
                    size.width >= (dock && _queueOpen ? 980 : 800) &&
                    platform != TargetPlatform.iOS,
                tab: _tab,
                opened: _opened,
                playlists: playlists,
                onTab: tab,
                onPlaylist: _openPlaylist,
                onSettings: settings,
                onCreate: () => _createPlaylist(context),
              ),
            Expanded(
              key: const ValueKey('library'),
              child: CurrentItem(
                playback,
                (item) => IndexedStack(
                  index: _tab,
                  children: [
                    CatalogScreen(
                      load: _loadCatalog,
                      downloads: widget.downloads,
                      onSelect: playback.select,
                      onSongMenu: menu,
                      onOpenSettings: settings,
                      currentId: item?.id,
                    ),
                    DownloadsScreen(
                      downloads: widget.downloads,
                      onSelect:
                          (songs, song) => playback.select(
                            songs,
                            song,
                            from: 'dai Download',
                          ),
                      onSongMenu: menu,
                      onOpenSettings: settings,
                      currentId: item?.id,
                    ),
                    PlaylistsScreen(
                      snapshot: snapshot,
                      opened: _opened,
                      onOpen: _openPlaylist,
                      onCreate: () => _createPlaylist(context),
                      store: widget.playlists,
                      library: _library,
                      onSelect:
                          (songs, song, name) =>
                              playback.select(songs, song, from: 'da «$name»'),
                      onSongMenu: menu,
                      active: _tab == 2,
                      currentId: item?.id,
                    ),
                  ],
                ),
              ),
            ),
            if (dock && _queueOpen)
              SizedBox(
                width: (size.width * .275).clamp(290.0, 380.0),
                child: Material(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  child: SafeArea(
                    left: false,
                    child: QueuePanel(playback, onClose: toggleQueue),
                  ),
                ),
              ),
          ],
        ),
        bottomNavigationBar:
            sidebar
                ? DesktopPlayer(
                  playback,
                  onOpen: open,
                  queueOpen: dock && _queueOpen,
                  onQueue:
                      dock
                          ? toggleQueue
                          : () => QueueButton.show(context, playback),
                )
                : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MiniPlayer(playback, onOpen: open),
                    NavigationBar(
                      selectedIndex: _tab,
                      onDestinationSelected: tab,
                      destinations: const [
                        NavigationDestination(
                          icon: Icon(Icons.cloud_outlined),
                          label: 'Catalogo',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.download_for_offline_outlined),
                          label: 'Download',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.queue_music),
                          label: 'Playlist',
                        ),
                      ],
                    ),
                  ],
                ),
      ),
    );
  }
}
