import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const _tabs = [
    (Icons.nightlife_outlined, Icons.nightlife, 'Tonight'),
    (Icons.explore_outlined, Icons.explore, 'Explore'),
    (Icons.confirmation_number_outlined, Icons.confirmation_number, 'Tickets'),
    (Icons.favorite_border, Icons.favorite, 'Saved'),
    (Icons.person_outline, Icons.person, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    body: shell,
    bottomNavigationBar: NavigationBar(
      selectedIndex: shell.currentIndex,
      onDestinationSelected: (i) =>
          shell.goBranch(i, initialLocation: i == shell.currentIndex),
      destinations: [
        for (final (icon, selected, label) in _tabs)
          NavigationDestination(
            icon: Icon(icon),
            selectedIcon: Icon(selected),
            label: label,
          ),
      ],
    ),
  );
}
