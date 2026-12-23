import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/failure.dart';
import '../../auth/screens/login_screen.dart' show looksLikeEmail;
import '../../auth/screens/register_screen.dart' show isStrongPassword;

/// Change the sign-in password or email. Both ask for the current password.
class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen({super.key});
  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  final _passwordForm = GlobalKey<FormState>();
  final _emailForm = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _again = TextEditingController();
  final _email = TextEditingController();
  final _emailPassword = TextEditingController();

  @override
  void dispose() {
    for (final c in [_current, _new, _again, _email, _emailPassword]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _changePassword() async {
    if (!_passwordForm.currentState!.validate()) return;
    final auth = context.read<AuthRepository>();
    await auth.reauthenticate(_current.text).timeout(actionTimeout);
    await auth.updatePassword(_new.text).timeout(actionTimeout);
    if (!mounted) return;
    for (final c in [_current, _new, _again]) {
      c.clear();
    }
    showDone(context, AppLocalizations.of(context)!.passwordChanged);
  }

  Future<void> _changeEmail() async {
    if (!_emailForm.currentState!.validate()) return;
    final auth = context.read<AuthRepository>();
    final email = _email.text.trim();
    await auth.reauthenticate(_emailPassword.text).timeout(actionTimeout);
    await auth.requestEmailChange(email).timeout(actionTimeout);
    if (!mounted) return;
    _email.clear();
    _emailPassword.clear();
    showDone(context, AppLocalizations.of(context)!.emailLinkSent(email));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    String? needed(String? v) => v == null || v.isEmpty ? l10n.required : null;
    final email = context.read<AuthRepository>().currentUser?.email ?? '';
    return Scaffold(
      appBar: AppBar(title: Text(l10n.accountSettings)),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        SectionHeader(l10n.changePassword),
        CPlusCard(
          child: Form(
            key: _passwordForm,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _PasswordField(controller: _current, label: l10n.currentPassword, validator: needed),
              const SizedBox(height: 14),
              _PasswordField(
                controller: _new, label: l10n.newPassword, helper: l10n.passwordRule,
                validator: (v) => needed(v) ?? (isStrongPassword(v!) ? null : l10n.passwordRule),
              ),
              const SizedBox(height: 14),
              _PasswordField(
                controller: _again, label: l10n.confirmPassword,
                validator: (v) => needed(v) ?? (v == _new.text ? null : l10n.passwordsDoNotMatch),
              ),
              const SizedBox(height: 18),
              ActionButton(label: l10n.changePassword, onPressed: _changePassword),
            ]),
          ),
        ),
        const SizedBox(height: 24),
        SectionHeader(l10n.changeEmail),
        CPlusCard(
          child: Form(
            key: _emailForm,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l10n.currentEmail(email), style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 14),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: InputDecoration(labelText: l10n.newEmail, prefixIcon: const Icon(Icons.email_outlined)),
                validator: (v) => needed(v) ?? (looksLikeEmail(v!) ? null : l10n.errInvalidEmail),
              ),
              const SizedBox(height: 14),
              _PasswordField(controller: _emailPassword, label: l10n.currentPassword, validator: needed),
              const SizedBox(height: 10),
              Text(l10n.changeEmailNote, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTheme.muted)),
              const SizedBox(height: 18),
              ActionButton(label: l10n.changeEmail, onPressed: _changeEmail),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? helper;
  final String? Function(String?) validator;
  const _PasswordField({required this.controller, required this.label, this.helper, required this.validator});
  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        obscureText: _hidden,
        validator: widget.validator,
        decoration: InputDecoration(
          labelText: widget.label,
          helperText: widget.helper,
          helperMaxLines: 2,
          errorMaxLines: 2,
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            icon: Icon(_hidden ? Icons.visibility_off : Icons.visibility),
            onPressed: () => setState(() => _hidden = !_hidden),
          ),
        ),
      );
}
