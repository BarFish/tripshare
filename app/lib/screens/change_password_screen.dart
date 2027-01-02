import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../controllers/auth_controller.dart';
import '../network/api_client.dart';
import '../network/error_codes.dart';
import '../theme.dart';
import '../validation.dart';
import 'auth_form.dart';
import 'form_errors.dart';

/// Change password (from Settings and activity). The current password is
/// asked again, and the new one twice: there is no "forgot password" yet,
/// so a typo in the new one would lock the user out.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _repeat = TextEditingController();

  bool _busy = false;
  String? _currentError; // 201: under the current password
  String? _newError; // the server's 106: under the new password
  String? _error; // anything else, above the button

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _repeat.dispose();
    super.dispose();
  }

  String? _matches(String? value) =>
      value == _new.text ? null : "The passwords don't match";

  Future<void> _submit() async {
    setState(() {
      _currentError = null;
      _newError = null;
      _error = null;
    });
    if (!_form.currentState!.validate()) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .changePassword(_current.text, _new.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password changed'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.pop();
    } on ApiException catch (error) {
      if (!mounted) return; // a session error logged out: the page is gone
      setState(() {
        if (error.code == ErrorCodes.invalidCredentials) {
          _currentError = 'Wrong password';
        } else if (error.code == ErrorCodes.validationError) {
          // Only the new password can break a rule (its message starts
          // with "password:"); the app's own text reads better.
          _newError = passwordRule;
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
      appBar: AppBar(title: const Text('Change password')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              const Text(
                'You stay logged in on this phone. Every other phone '
                'is logged out.',
                style: TextStyle(color: AppColors.gray),
              ),
              const SizedBox(height: 24),
              PasswordField(
                label: 'Current password',
                controller: _current,
                validator: notEmpty('Enter your current password'),
                forceErrorText: _currentError,
                onChanged: (_) => setState(() => _currentError = null),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              PasswordField(
                label: 'New password',
                controller: _new,
                validator: validatePassword,
                forceErrorText: _newError,
                onChanged: (_) => setState(() => _newError = null),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              PasswordField(
                label: 'Repeat new password',
                controller: _repeat,
                validator: _matches,
                onSubmitted: _submit,
              ),
              FormErrorText(_error),
              SubmitButton(
                label: 'Change password',
                busy: _busy,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
