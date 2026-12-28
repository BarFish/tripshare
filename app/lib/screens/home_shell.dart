import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../controllers/auth_controller.dart';
import '../widgets/avatar.dart';
import '../widgets/floating_nav_bar.dart';

/// The tabs (design §5.1) in the floating bar: Home, Chat, Search and
/// Profile in the dark pill, and Create as the separate + button.
class HomeShell extends ConsumerWidget {
  /// From go_router: shows the current tab and switches between tabs.
  /// Each tab keeps its own pages while another tab is open.
  final StatefulNavigationShell shell;

  const HomeShell({super.key, required this.shell});

  // The branch numbers in router.dart: 0 home, 1 chat, 2 create,
  // 3 search, 4 profile. The pill shows these, in this order:
  static const _pillBranches = [0, 1, 3, 4];
  static const _createBranch = 2;

  void _open(int branch) => shell.goBranch(
    branch,
    // Tapping the open tab again goes back to its first page.
    initialLocation: branch == shell.currentIndex,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(authControllerProvider).value?.displayName ?? '';
    final selected = _pillBranches.indexOf(shell.currentIndex);

    // Regular icon when closed, filled icon when open.
    Widget Function(bool) icon(IconData closed, IconData open) =>
        (isOpen) => Icon(isOpen ? open : closed);

    return Scaffold(
      // The page goes on under the bar, so the bar floats above it.
      // Scaffold then adds the bar's height to the page's bottom padding,
      // so a page's SafeArea keeps its content above the bar.
      extendBody: true,
      body: shell,
      bottomNavigationBar: FloatingNavBar(
        selected: selected == -1 ? null : selected,
        onSelect: (index) => _open(_pillBranches[index]),
        onCreate: () => _open(_createBranch),
        items: [
          FloatingNavItem(
            'Home',
            icon(PhosphorIconsRegular.house, PhosphorIconsFill.house),
          ),
          FloatingNavItem(
            'Chat',
            icon(
              PhosphorIconsRegular.chatCircleDots,
              PhosphorIconsFill.chatCircleDots,
            ),
          ),
          FloatingNavItem(
            'Search',
            icon(
              PhosphorIconsRegular.magnifyingGlass,
              PhosphorIconsFill.magnifyingGlass,
            ),
          ),
          FloatingNavItem('Profile', (_) => Avatar(name: name, size: 28)),
        ],
      ),
    );
  }
}
