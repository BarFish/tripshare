import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../controllers/auth_controller.dart';
import '../validation.dart';
import 'auth_form.dart';
import 'form_errors.dart';

/// S1 Login (design §5.1): email, password, Log in, link to sign up.
/// The look follows login_1.png.
/// Every login error is one general message (design §5.4).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .login(_email.text.trim(), _password.text);
      // Success: the router sees "logged in" and opens the tabs.
    } catch (error) {
      if (mounted) setState(() => _error = generalErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthFormLayout(
      title: 'Log in',
      subtitle: 'Welcome back! Log in to continue your adventure.',
      onBack: _busy ? null : () => context.go('/welcome'),
      children: [
        Form(
          key: _form,
          child: Column(
            children: [
              LabeledField(
                label: 'Email',
                hint: 'name@example.com',
                icon: PhosphorIconsRegular.envelopeSimple,
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: notEmpty('Enter your email'),
              ),
              const SizedBox(height: 20),
              PasswordField(
                controller: _password,
                label: 'Password',
                validator: notEmpty('Enter your password'),
                onSubmitted: _submit,
              ),
            ],
          ),
        ),
        FormErrorText(_error),
        SubmitButton(label: 'Log in', busy: _busy, onPressed: _submit),
        const SizedBox(height: 16),
        AuthSwitchLink(
          question: "Don't have an account?",
          action: 'Sign up',
          onPressed: _busy ? null : () => context.go('/welcome/register'),
        ),
      ],
    );
  }
}
