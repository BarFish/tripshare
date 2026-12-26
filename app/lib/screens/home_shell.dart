import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// The 5 tabs at the bottom (design §5.1): Home, Chat, Create, Search,
/// Profile. Icons only; the labels are still there for screen readers.
class HomeShell extends StatelessWidget {
  /// From go_router: shows the current tab and switches between tabs.
  /// Each tab keeps its own pages while another tab is open.
  final StatefulNavigationShell shell;

  const HomeShell({super.key, required this.shell});

  static const _tabs = [
    (Icons.home_outlined, Icons.home, 'Home'),
    (Icons.chat_bubble_outline, Icons.chat_bubble, 'Chat'),
    (Icons.add_box_outlined, Icons.add_box, 'Create'),
    (Icons.search, Icons.search, 'Search'),
    (Icons.person_outline, Icons.person, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
        onDestinationSelected: (index) => shell.goBranch(
          index,
          // Tapping the open tab again goes back to its first page.
          initialLocation: index == shell.currentIndex,
        ),
        destinations: [
          for (final (icon, selectedIcon, label) in _tabs)
            NavigationDestination(
              icon: Icon(icon),
              selectedIcon: Icon(selectedIcon),
              label: label,
              tooltip: label,
            ),
        ],
      ),
    );
  }
}
