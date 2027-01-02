import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../config.dart';
import '../controllers/auth_controller.dart';
import '../controllers/profile_controller.dart';
import '../network/api_client.dart';
import '../network/error_codes.dart';
import '../theme.dart';
import '../validation.dart';
import 'auth_form.dart';
import 'form_errors.dart';

/// Settings and activity (design S14), opened by ☰ on My Profile.
/// It covers the whole screen (no nav bar); AppBar adds the back arrow.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _loggingOut = false;

  /// While UPDATE_PROFILE is sent: the value the switch moved to.
  /// null = nothing is being sent, so the switch shows the profile's value.
  bool? _sendingPrivate;

  Future<void> _logout() async {
    setState(() => _loggingOut = true);
    // Never throws: it logs out on the phone even when offline.
    // The router then replaces every page with Welcome.
    await ref.read(authControllerProvider.notifier).logout();
    if (mounted) setState(() => _loggingOut = false);
  }

  /// The switch moves at once and can't be moved again while it is sent.
  /// On an error it goes back (the profile didn't change) and says why.
  Future<void> _setPrivate(bool private) async {
    setState(() => _sendingPrivate = private);
    try {
      await ref
          .read(profileControllerProvider.notifier)
          .setAccountType(private: private);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(generalErrorMessage(error)),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sendingPrivate = null);
    }
  }

  void _about() => showAboutDialog(
    context: context,
    applicationName: 'TripShare',
    applicationVersion: AppConfig.version,
    applicationLegalese:
        'Map data: Natural Earth (public domain).\n'
        'Font: Outfit (SIL Open Font License).',
  );

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileControllerProvider).valueOrNull;
    final sending = _sendingPrivate != null;
    final red = Theme.of(context).colorScheme.error;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings and activity')),
      body: SafeArea(
        child: ListView(
          children: [
            const _Section('Your activity'),
            ListTile(
              leading: const Icon(PhosphorIconsRegular.bookmarkSimple),
              title: const Text('Saved'),
              trailing: const Icon(PhosphorIconsRegular.caretRight, size: 18),
              onTap: () => context.push('/profile/settings/saved'),
            ),
            const _Section('Account'),
            SwitchListTile(
              secondary: const Icon(PhosphorIconsRegular.lock),
              title: const Text('Private account'),
              value: _sendingPrivate ?? profile?.isPrivate ?? false,
              // Off while sending, and until the profile is loaded.
              onChanged: sending || profile == null ? null : _setPrivate,
            ),
            ListTile(
              leading: const Icon(PhosphorIconsRegular.key),
              title: const Text('Change password'),
              trailing: const Icon(PhosphorIconsRegular.caretRight, size: 18),
              onTap: () => context.push('/profile/settings/password'),
            ),
            const _Section('About'),
            ListTile(
              leading: const Icon(PhosphorIconsRegular.info),
              title: const Text('About TripShare'),
              subtitle: const Text('Version ${AppConfig.version}'),
              onTap: _about,
            ),
            const Divider(height: 32),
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
            ListTile(
              leading: Icon(PhosphorIconsRegular.trash, color: red),
              title: Text('Delete account', style: TextStyle(color: red)),
              onTap: () => showDialog<void>(
                context: context,
                builder: (_) => const DeleteAccountDialog(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small gray heading over a group of rows.
class _Section extends StatelessWidget {
  final String title;

  const _Section(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.gray,
        ),
      ),
    );
  }
}

/// "Delete account?" with the password asked again (design §4.4).
/// On success AuthController forgets the token, and the router replaces
/// every page (this dialog too) with Welcome.
class DeleteAccountDialog extends ConsumerStatefulWidget {
  const DeleteAccountDialog({super.key});

  @override
  ConsumerState<DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<DeleteAccountDialog> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _busy = false;
  String? _wrong; // 201: under the field
  String? _error; // anything else

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _wrong = null;
      _error = null;
    });
    if (!_form.currentState!.validate()) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .deleteAccount(_password.text);
      // Logged out now: the router is opening Welcome.
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.code == ErrorCodes.invalidCredentials) {
          _wrong = 'Wrong password';
        } else {
          _error = generalErrorMessage(error);
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = generalErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final red = Theme.of(context).colorScheme.error;

    return AlertDialog(
      title: const Text('Delete account?'),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Your account and everything in it will be deleted. '
                'This cannot be undone.',
                style: TextStyle(color: AppColors.gray),
              ),
              const SizedBox(height: 16),
              PasswordField(
                label: 'Password',
                controller: _password,
                validator: notEmpty('Enter your password'),
                forceErrorText: _wrong,
                onChanged: (_) => setState(() => _wrong = null),
                onSubmitted: _delete,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: red)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: red,
            minimumSize: const Size(0, 44),
          ),
          onPressed: _busy ? null : _delete,
          child: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Delete'),
        ),
      ],
    );
  }
}
