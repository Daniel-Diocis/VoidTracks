import 'package:flutter/material.dart';

/// Both playlists and tracks use square covers with a two-line caption.
class LibraryGrid extends StatelessWidget {
  const LibraryGrid({super.key, required this.count, required this.builder});
  final int count;
  final Widget Function(BuildContext, int, double) builder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) {
      const gap = 16.0;
      final columns = ((space.maxWidth - gap) / 176).floor().clamp(1, 10);
      final size = (space.maxWidth - gap * (columns + 1)) / columns;
      final caption = 24 + MediaQuery.textScalerOf(context).scale(38);
      return GridView.builder(
        primary: false,
        padding: const EdgeInsets.all(gap),
        itemCount: count,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisExtent: size + caption,
          mainAxisSpacing: 8,
          crossAxisSpacing: gap,
        ),
        itemBuilder: (context, i) => builder(context, i, size),
      );
    },
  );
}

class LibraryCard extends StatelessWidget {
  const LibraryCard({
    super.key,
    required this.cover,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.trailing,
    this.onMenu,
    this.selected = false,
    this.overlay,
  });

  final Widget cover;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget trailing;
  final VoidCallback? onMenu;
  final bool selected;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        onLongPress: onMenu,
        onSecondaryTap: onMenu,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                Container(
                  foregroundDecoration:
                      selected
                          ? BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: theme.colorScheme.primary,
                              width: 3,
                            ),
                          )
                          : null,
                  child: cover,
                ),
                if (overlay != null)
                  Positioned(top: 5, right: 5, child: overlay!),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Tooltip(
                    message: '$title · $subtitle',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: selected ? theme.colorScheme.primary : null,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                trailing,
              ],
            ),
          ],
        ),
      ),
    );
  }
}
