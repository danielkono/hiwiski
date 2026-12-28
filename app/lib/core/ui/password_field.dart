import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show TextInput;
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import '../theme/hiwiski_symbols.dart';

/// A password field with an eye toggle.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.autofocus = false,
    this.errorText,
    @visibleForTesting this.web = kIsWeb,
  });

  final TextEditingController controller;
  final String label;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;
  final bool autofocus;
  final String? errorText;

  /// Whether the app runs in a browser — set by tests.
  final bool web;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  /// In a browser, every field typed into is kept as a hidden form in the page — a
  /// password with its value — for the browser to offer saving it, until the
  /// autofill context is finished. Nothing finished it: after the setup the
  /// administrator's and the backup's passwords stayed readable in the page until it
  /// was reloaded. The field gone, its forms go too; nothing is offered for saving.
  @override
  void dispose() {
    if (widget.web) TextInput.finishAutofillContext(shouldSave: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return TextField(
      controller: widget.controller,
      obscureText: _hidden,
      autofocus: widget.autofocus,
      textInputAction: widget.textInputAction,
      onSubmitted: (_) => widget.onSubmitted?.call(),
      decoration: InputDecoration(
        labelText: widget.label,
        errorText: widget.errorText,
        suffixIcon: IconButton(
          icon: Icon(
            _hidden ? HiwiskiSymbols.visibility : HiwiskiSymbols.visibilityOff,
          ),
          onPressed: () => setState(() => _hidden = !_hidden),
          tooltip: _hidden ? l.loginShowPassword : l.loginHidePassword,
        ),
      ),
    );
  }
}
