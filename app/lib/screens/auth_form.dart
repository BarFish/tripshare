import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme.dart';
import '../widgets/pale_background.dart';
import '../widgets/round_back_button.dart';

/// The shared layout of Login and Register (login_1.png): the pale
/// background, a round back button to Welcome, a title on the left with a gray line
/// under it, then the form. At most 400 wide; it scrolls when the keyboard
/// takes space.
class AuthFormLayout extends StatelessWidget {
  final String title;
  final String subtitle;

  /// What the back button does; null disables it (while sending).
  final VoidCallback? onBack;
  final List<Widget> children;

  const AuthFormLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onBack,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: PaleBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: RoundBackButton(onPressed: onBack),
                    ),
                    const SizedBox(height: 24),
                    Text(title, style: text.headlineMedium),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: text.bodyLarge?.copyWith(color: AppColors.gray),
                    ),
                    const SizedBox(height: 32),
                    ...children,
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

/// A field with its label above it and an icon inside it (login_1.png).
/// Everything else is passed on to the TextFormField unchanged.
class LabeledField extends StatelessWidget {
  final String label;
  final String hint;

  /// null: no icon (a field of several lines, like the bio).
  final IconData? icon;
  final TextEditingController controller;
  final String? Function(String?) validator;
  final String? forceErrorText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final Iterable<String>? autofillHints;
  final bool obscureText;
  final Widget? suffixIcon;

  /// Several lines (the bio): e.g. minLines 3, maxLines 5, and then
  /// keyboardType multiline, so Enter adds a line.
  final int minLines;
  final int maxLines;

  /// Keyboard corrections: off by default (emails, usernames, names).
  final bool autocorrect;

  const LabeledField({
    super.key,
    required this.label,
    required this.hint,
    this.icon,
    required this.controller,
    required this.validator,
    this.forceErrorText,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.autofillHints,
    this.obscureText = false,
    this.suffixIcon,
    this.minLines = 1,
    this.maxLines = 1,
    this.autocorrect = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          minLines: minLines,
          maxLines: maxLines,
          autocorrect: autocorrect && !obscureText,
          // No keyboard suggestions for passwords (they could be learned).
          enableSuggestions: !obscureText,
          textInputAction: textInputAction,
          autofillHints: autofillHints,
          validator: validator,
          forceErrorText: forceErrorText,
          onChanged: onChanged,
          onFieldSubmitted: (_) => onSubmitted?.call(),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: icon == null ? null : Icon(icon, size: 20),
            suffixIcon: suffixIcon,
          ),
        ),
      ],
    );
  }
}

/// The red general error above the button (nothing when [message] is null).
class FormErrorText extends StatelessWidget {
  final String? message;

  const FormErrorText(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    final text = message;
    if (text == null) return const SizedBox(height: 24);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    );
  }
}

/// A full-width button that shows a spinner and is disabled while [busy],
/// so the request can't be sent twice (design §5.3).
class SubmitButton extends StatelessWidget {
  final String label;
  final bool busy;
  final VoidCallback onPressed;

  const SubmitButton({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      child: busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(label),
    );
  }
}

/// A password field: a lock icon, dots for the hint, and an eye button
/// that shows or hides what was typed.
class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? Function(String?) validator;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;

  /// An error from the server (e.g. "Wrong password"), shown under it.
  final String? forceErrorText;
  final ValueChanged<String>? onChanged;

  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.validator,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.forceErrorText,
    this.onChanged,
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: widget.label,
      hint: '••••••••',
      icon: PhosphorIconsRegular.lockSimple,
      controller: widget.controller,
      validator: widget.validator,
      forceErrorText: widget.forceErrorText,
      onChanged: widget.onChanged,
      obscureText: _hidden,
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      suffixIcon: IconButton(
        tooltip: _hidden ? 'Show password' : 'Hide password',
        icon: Icon(
          _hidden ? PhosphorIconsRegular.eyeSlash : PhosphorIconsRegular.eye,
          size: 20,
        ),
        onPressed: () => setState(() => _hidden = !_hidden),
      ),
    );
  }
}

/// The line under the button: "Don't have an account? Sign up", where
/// only the blue [action] can be tapped.
class AuthSwitchLink extends StatelessWidget {
  final String question;
  final String action;
  final VoidCallback? onPressed;

  const AuthSwitchLink({
    super.key,
    required this.question,
    required this.action,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(question, style: const TextStyle(color: AppColors.gray)),
        TextButton(onPressed: onPressed, child: Text(action)),
      ],
    );
  }
}
