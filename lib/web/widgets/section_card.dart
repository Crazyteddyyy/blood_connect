import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// One section of a staff page: a coloured icon, a title with its count,
/// and a body that opens and closes when the header is tapped.
///
/// The header reads `Title (3)`. An open section with nothing in it shows
/// [emptyText]. The page keeps track of which sections are open.
class SectionCard extends StatelessWidget {
  final String title;
  final int count;
  final IconData icon;

  /// The icon colour, and the soft colour behind it.
  final Color color;
  final Color background;
  final bool open;
  final VoidCallback onToggle;

  /// What to show when there is nothing in the section.
  final String emptyText;

  /// The content: usually a table. Only built while the section is open.
  final Widget Function() builder;

  const SectionCard({
    super.key,
    required this.title,
    required this.count,
    required this.icon,
    required this.color,
    required this.background,
    required this.open,
    required this.onToggle,
    required this.builder,
    this.emptyText = 'None here.',
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: background,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 20, color: color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '$title ($count)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Icon(
                    open ? Icons.expand_less : Icons.expand_more,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (open)
            count == 0
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Text(
                      emptyText,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                : builder(),
        ],
      ),
    );
  }
}

/// A table that scrolls sideways when the window is narrow.
class SectionTable extends StatelessWidget {
  final double minWidth;
  final DataTable table;
  const SectionTable({super.key, required this.minWidth, required this.table});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: minWidth),
        child: table,
      ),
    );
  }
}
