import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/song.dart';

enum LibraryView { list, grid }

class LibraryViewPreference extends ValueNotifier<LibraryView?> {
  LibraryViewPreference(this._prefs)
    : super(
        LibraryView.values
            .where((v) => v.name == _prefs.getString(_key))
            .firstOrNull,
      );

  static const _key = 'appearance.libraryView';
  final SharedPreferences _prefs;

  LibraryView? resolve(TargetPlatform platform, Size size) {
    if (platform == TargetPlatform.macOS) return value ?? LibraryView.list;
    if (size.shortestSide < 600) return null;
    return value ??
        (platform == TargetPlatform.iOS ? LibraryView.grid : LibraryView.list);
  }

  Future<void> select(LibraryView view) async {
    final previous = value;
    value = view;
    try {
      if (!await _prefs.setString(_key, view.name)) {
        throw StateError('Impossibile salvare la vista');
      }
    } catch (_) {
      if (value == view) value = previous;
      rethrow;
    }
  }
}

/// One shared choice across all sections. Phones keep the original controls.
class LibraryLayout extends InheritedWidget {
  const LibraryLayout({
    super.key,
    required this.view,
    required this.sidebar,
    required this.onSelect,
    required this.favorites,
    required this.onFavorite,
    required super.child,
  });

  final LibraryView? view;
  final bool sidebar;
  final ValueChanged<LibraryView> onSelect;
  final Set<String> favorites;
  final ValueChanged<Song> onFavorite;

  static LibraryLayout? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LibraryLayout>();

  @override
  bool updateShouldNotify(LibraryLayout oldWidget) =>
      view != oldWidget.view ||
      sidebar != oldWidget.sidebar ||
      favorites != oldWidget.favorites ||
      onFavorite != oldWidget.onFavorite;
}

class ViewSwitch extends StatelessWidget {
  const ViewSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final layout = LibraryLayout.of(context);
    if (layout == null || layout.view == null) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (mode, icon, title) in const [
          (LibraryView.list, Icons.view_list_rounded, 'Elenco'),
          (LibraryView.grid, Icons.grid_view_rounded, 'Griglia'),
        ])
          IconButton(
            tooltip: title,
            isSelected: mode == layout.view,
            style: IconButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              backgroundColor:
                  mode == layout.view ? colors.secondaryContainer : null,
              foregroundColor:
                  mode == layout.view
                      ? colors.onSecondaryContainer
                      : colors.onSurfaceVariant,
            ),
            onPressed: () => layout.onSelect(mode),
            icon: Icon(icon, size: 22),
          ),
      ],
    );
  }
}

class FavoriteButton extends StatelessWidget {
  const FavoriteButton(this.song, {super.key});
  final Song song;

  @override
  Widget build(BuildContext context) {
    final layout = LibraryLayout.of(context)!;
    final active = layout.favorites.contains(song.libraryId);
    return IconButton(
      tooltip: active ? 'Rimuovi dai preferiti' : 'Aggiungi ai preferiti',
      icon: Icon(active ? Icons.favorite : Icons.favorite_border, size: 20),
      color: active ? Theme.of(context).colorScheme.primary : null,
      onPressed: () => layout.onFavorite(song),
    );
  }
}
