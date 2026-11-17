import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// One entry in the side menu.
class RailItem {
  final String label;
  final IconData icon;

  /// Red number on the icon. 0 hides it.
  final int badge;

  const RailItem(this.label, this.icon, {this.badge = 0});
}

/// The side menu shared by the hospital and admin websites.
/// Wide window: icons with words. Narrow window: icons only.
class StaffRail extends StatelessWidget {
  final List<RailItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Small line under the brand, e.g. "Blood Bank Admin". Wide only.
  final String? roleLabel;

  const StaffRail({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.roleLabel,
  });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return NavigationRail(
      extended: wide,
      selectedIndex: selectedIndex,
      onDestinationSelected: onSelected,
      leading: Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.bloodtype,
                  color: Colors.white, size: 22),
            ),
            if (wide) ...[
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Blood Connect',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15)),
                  if (roleLabel != null)
                    Text(roleLabel!,
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textSecondary)),
                ],
              ),
            ],
          ],
        ),
      ),
      destinations: [
        for (final item in items)
          NavigationRailDestination(
            icon: item.badge > 0
                ? Badge(label: Text('${item.badge}'), child: Icon(item.icon))
                : Icon(item.icon),
            label: Text(item.label),
          ),
      ],
    );
  }
}

/// Stand-in for a page that is built in a later part.
class ComingSoonPage extends StatelessWidget {
  final String title;
  final IconData icon;

  const ComingSoonPage({super.key, required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: AppColors.textHint),
          const SizedBox(height: 8),
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const Text('Coming in the next part.'),
        ],
      ),
    );
  }
}
