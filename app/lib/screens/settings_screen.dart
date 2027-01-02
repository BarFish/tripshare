import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../controllers/auth_controller.dart';

/// Settings and activity (design S14), opened by ☰ on My Profile.
/// It covers the whole screen (no nav bar); AppBar adds the back arrow.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _loggingOut = false;

  Future<void> _logout() async {
    setState(() => _loggingOut = true);
    // Never throws: it logs out on the phone even when offline.
    // The router then replaces every page with Welcome.
    await ref.read(authControllerProvider.notifier).logout();
    if (mounted) setState(() => _loggingOut = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings and activity')),
      body: SafeArea(
        child: ListView(
          children: [
            ListTile(
              leading: const Icon(PhosphorIconsRegular.signOut),
              title: const Text('Log out'),
              // A second tap while the first is still sending does nothing.
              enabled: !_loggingOut,
              onTap: _logout,
              trailing: _loggingOut
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
