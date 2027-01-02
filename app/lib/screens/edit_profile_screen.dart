import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../controllers/profile_controller.dart';
import '../network/api_client.dart';
import '../network/error_codes.dart';
import '../theme.dart';
import '../validation.dart';
import '../widgets/avatar.dart';
import 'auth_form.dart';
import 'form_errors.dart';

/// Edit Profile (design S10): the display name and the bio, then Save.
/// Opened from My Profile, over the whole screen. ("Change photo" comes
/// with profile photos.)
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _bio;

  bool _busy = false;
  String? _nameError; // the server's 106 for the name (under the field)
  String? _bioError; // the server's 106 for the bio
  String? _error; // any other error, above the button

  @override
  void initState() {
    super.initState();
    // The fields start with the current values.
    final profile = ref.read(profileControllerProvider).valueOrNull;
    _name = TextEditingController(text: profile?.user.displayName ?? '');
    _bio = TextEditingController(text: profile?.bio ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _nameError = null;
      _bioError = null;
      _error = null;
    });
    if (!_form.currentState!.validate()) return; // the rules: nothing sent

    // The server trims too; trimming here lets "nothing changed" be seen.
    final name = _name.text.trim();
    final bio = _bio.text.trim();
    final profile = ref.read(profileControllerProvider).valueOrNull;
    if (profile != null &&
        name == profile.user.displayName &&
        bio == (profile.bio ?? '')) {
      context.pop(); // nothing to send
      return;
    }

    setState(() => _busy = true);
    try {
      await ref
          .read(profileControllerProvider.notifier)
          .updateProfile(displayName: name, bio: bio);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile saved'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.pop();
    } on ApiException catch (error) {
      // A 204/205/206 already logged out (ProfileController): this page
      // is gone, so there is nothing to show.
      if (!mounted) return;
      setState(() {
        // The server's 106 message starts with the field's name.
        if (error.code == ErrorCodes.validationError &&
            error.message.startsWith('display_name')) {
          _nameError = displayNameRule;
        } else if (error.code == ErrorCodes.validationError &&
            error.message.startsWith('bio')) {
          _bioError = bioRule;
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
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              // The letter follows the name as it is typed.
              Center(
                child: ValueListenableBuilder(
                  valueListenable: _name,
                  builder: (_, value, _) => Avatar(name: value.text, size: 88),
                ),
              ),
              const SizedBox(height: 24),
              LabeledField(
                label: 'Name',
                hint: 'The name people see',
                icon: PhosphorIconsRegular.user,
                controller: _name,
                validator: validateDisplayName,
                forceErrorText: _nameError,
                onChanged: (_) => setState(() => _nameError = null),
              ),
              const SizedBox(height: 16),
              LabeledField(
                label: 'Bio',
                hint: 'A few words about you and your trips',
                controller: _bio,
                validator: validateBio,
                forceErrorText: _bioError,
                onChanged: (_) => setState(() => _bioError = null),
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                minLines: 3,
                maxLines: 6,
                autocorrect: true,
              ),
              _BioCounter(controller: _bio),
              FormErrorText(_error),
              SubmitButton(label: 'Save', busy: _busy, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}

/// "12 / 300" under the bio, red when too long. It counts what the server
/// counts: the characters after trimming.
class _BioCounter extends StatelessWidget {
  final TextEditingController controller;

  const _BioCounter({required this.controller});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (context, value, _) {
        final count = value.text.trim().runes.length;
        return Padding(
          padding: const EdgeInsets.only(top: 6, right: 12),
          child: Text(
            '$count / $bioMaxLength',
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 13,
              color: count > bioMaxLength
                  ? Theme.of(context).colorScheme.error
                  : AppColors.gray,
            ),
          ),
        );
      },
    );
  }
}
