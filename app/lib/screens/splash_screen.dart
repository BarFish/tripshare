import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../controllers/auth_controller.dart';
import '../theme.dart';
import '../widgets/logo.dart';
import '../widgets/pale_background.dart';

/// Shown while the saved token is checked at start. If the server can't be
/// reached: a message and Retry (design §5.3); the token is kept.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final offline = auth.hasError && !auth.isLoading;

    return Scaffold(
      body: PaleBackground(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const TripShareLogo(size: 48),
                    const SizedBox(height: 40),
                    if (offline) ...[
                      Text(
                        "Can't reach the server",
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Check your connection and try again.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.gray),
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: () => ref
                            .read(authControllerProvider.notifier)
                            .restoreSession(),
                        child: const Text('Retry'),
                      ),
                    ] else
                      const CircularProgressIndicator(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
