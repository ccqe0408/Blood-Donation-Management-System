import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/errors.dart';
import '../../../config/theme.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/offline.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';

/// Why a new password is not accepted, or null: the same rule as My Profile
/// in the web console.
String? passwordProblem(String next) {
  if (next.length < 8) return 'Use at least 8 characters.';
  if (!RegExp('[A-Za-z]').hasMatch(next) || !RegExp('[0-9]').hasMatch(next)) return 'Use at least one letter and one number.';
  return null;
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController(), _next = TextEditingController(), _again = TextEditingController();
  bool _busy = false;
  bool _shown = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final c in [_current, _next, _again]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [_current, _next, _again]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final auth = context.read<AuthBloc>().state as AuthAuthenticated;
    final admins = context.read<AdminRepository>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() { _busy = true; _error = null; });
    try {
      await context.read<AuthRepository>().changePassword(current: _current.text, next: _next.text);
      await admins.notePasswordChanged(auth.userId, auth.name);
      messenger.showSnackBar(const SnackBar(content: Text('Password changed. Use the new one next time you sign in.')));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      final wrong = e is FirebaseAuthException && const ['wrong-password', 'invalid-credential', 'invalid-login-credentials'].contains(e.code);
      if (mounted) setState(() { _busy = false; _error = wrong ? 'Your current password is not right.' : friendlyError(e); });
    }
  }

  Widget _field(TextEditingController c, String label, {String? problem, String? helper}) => TextField(
        controller: c,
        obscureText: !_shown,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(labelText: label, errorText: problem, helperText: helper, errorMaxLines: 2),
      );

  @override
  Widget build(BuildContext context) {
    final next = _next.text, again = _again.text;
    final problem = next.isEmpty
        ? null
        : passwordProblem(next) ?? (next == _current.text ? 'Choose a password different from the current one.' : null);
    final mismatch = again.isNotEmpty && again != next;
    final ready = !_busy && !OfflineScope.of(context) && _current.text.isNotEmpty && next.isNotEmpty && problem == null && again == next;
    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        _field(_current, 'Current password'),
        const SizedBox(height: 14),
        _field(_next, 'New password', problem: problem, helper: 'At least 8 characters, with letters and numbers'),
        const SizedBox(height: 14),
        _field(_again, 'New password again', problem: mismatch ? 'The two new passwords are not the same.' : null),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('Show passwords'),
          value: _shown,
          onChanged: (v) => setState(() => _shown = v ?? false),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: const TextStyle(color: AppTheme.crimson))),
        ElevatedButton(onPressed: ready ? _save : null, child: Text(_busy ? 'Changing…' : 'Change password')),
        const SizedBox(height: 12),
        const Text('Forgot your current password? Sign out and tap "Forgot password?" on the sign-in page.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: AppTheme.muted)),
      ]),
    );
  }
}
