import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../controllers/auth_controller.dart';
import '../network/api_client.dart';
import '../network/error_codes.dart';
import '../validation.dart';
import 'auth_form.dart';
import 'form_errors.dart';

/// S2 Register (design §5.1): username, email, password, confirm password.
/// The rules are checked here first; "email/username taken" comes from the
/// server and is shown under its field.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error; // general message above the button
  String? _usernameTaken; // 203, under the username field
  String? _emailTaken; // 202, under the email field

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _validateConfirm(String? value) =>
      value == _password.text ? null : "Passwords don't match";

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _error = null;
      _usernameTaken = null;
      _emailTaken = null;
    });
    if (!_form.currentState!.validate()) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .register(_username.text.trim(), _email.text.trim(), _password.text);
      // Success: registered and logged in; the router opens the tabs.
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.code == ErrorCodes.emailExists) {
          _emailTaken = 'This email is already registered';
        } else if (error.code == ErrorCodes.usernameExists) {
          _usernameTaken = 'This username is taken';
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
    return AuthFormLayout(
      title: 'Create your account',
      children: [
        Form(
          key: _form,
          child: Column(
            children: [
              TextFormField(
                controller: _username,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newUsername],
                validator: (value) => validateUsername(value?.trim()),
                forceErrorText: _usernameTaken,
                onChanged: (_) => setState(() => _usernameTaken = null),
                decoration: const InputDecoration(labelText: 'Username'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                validator: (value) => validateEmail(value?.trim()),
                forceErrorText: _emailTaken,
                onChanged: (_) => setState(() => _emailTaken = null),
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 16),
              PasswordField(
                controller: _password,
                label: 'Password',
                validator: validatePassword,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              PasswordField(
                controller: _confirm,
                label: 'Confirm password',
                validator: _validateConfirm,
                onSubmitted: _submit,
              ),
            ],
          ),
        ),
        FormErrorText(_error),
        SubmitButton(label: 'Sign up', busy: _busy, onPressed: _submit),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy ? null : () => context.go('/login'),
          child: const Text('Have an account? Log in'),
        ),
      ],
    );
  }
}
