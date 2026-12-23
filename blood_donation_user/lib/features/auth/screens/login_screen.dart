import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../config/theme.dart';
import '../../../repositories/repositories.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/cplus.dart';
import '../../../shared/failure.dart';
import '../../../shared/language_switch.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

/// something@something.something, without spaces.
bool looksLikeEmail(String v) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim());

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _friendlyAuthError(String raw) {
    final m = raw.toLowerCase();
    if (m.contains('user-not-found') || m.contains('no user record') || m.contains('invalid-credential') || m.contains('wrong-password') || m.contains('invalid-login-credentials')) {
      return AppLocalizations.of(context)!.errEmailOrPassword;
    }
    if (m.contains('invalid-email')) return AppLocalizations.of(context)!.errInvalidEmail;
    if (m.contains('user-disabled')) return AppLocalizations.of(context)!.errAccountDisabled;
    if (m.contains('too-many-requests')) return AppLocalizations.of(context)!.errTooManyAttempts;
    if (m.contains('network')) return AppLocalizations.of(context)!.errNetwork;
    return AppLocalizations.of(context)!.errTryAgain;
  }

  Future<void> _showForgotPasswordDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.read<AuthRepository>();
    final sent = await showDialog<bool>(
      context: context,
      builder: (_) => _ResetDialog(email: _emailController.text.trim(), send: auth.resetPassword),
    );
    if (sent == true && mounted) showDone(context, l10n.resetLinkSent);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      body: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthError) {
            final errorMsg = _friendlyAuthError(state.message);
            setState(() {
              _errorMessage = errorMsg;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(errorMsg),
                backgroundColor: AppTheme.error,
              ),
            );
          } else if (state is AuthAuthenticated) {
            context.go('/home');
          } else if (state is AuthLoading) {
            setState(() {
              _errorMessage = null;
            });
          }
        },
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Brand header on the ground colour
              Padding(
                padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8, bottom: 8),
                child: Column(
                  children: [
                    const Align(alignment: Alignment.centerRight, child: Padding(padding: EdgeInsets.only(right: 12), child: LanguageSwitch())),
                    const BrandMark(size: 52),
                    const SizedBox(height: 18),
                    Text(l10n.appTitle, style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 6),
                    Text(l10n.login, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted)),
                  ],
                ),
              ),

              // Form card
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _emailController,
                            decoration: InputDecoration(
                              labelText: l10n.email,
                              prefixIcon: const Icon(Icons.email_outlined),
                            ),
                            keyboardType: TextInputType.emailAddress,
                            validator: (v) {
                              if (v == null || v.isEmpty) return AppLocalizations.of(context)!.required;
                              if (!looksLikeEmail(v)) return AppLocalizations.of(context)!.errInvalidEmail;
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _passwordController,
                            decoration: InputDecoration(
                              labelText: l10n.password,
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                              ),
                            ),
                            obscureText: _obscurePassword,
                            validator: (v) => v == null || v.isEmpty ? AppLocalizations.of(context)!.required : null,
                          ),
                          if (_errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(color: AppTheme.error, fontSize: 13),
                              ),
                            ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _showForgotPasswordDialog,
                              child: Text(l10n.forgotPassword),
                            ),
                          ),
                          const SizedBox(height: 8),
                          BlocBuilder<AuthBloc, AuthState>(
                            builder: (context, state) {
                              return SizedBox(
                                height: 48,
                                child: ElevatedButton(
                                  onPressed: state is AuthLoading ? null : () {
                                    setState(() { _errorMessage = null; });
                                    if (_formKey.currentState!.validate()) {
                                      context.read<AuthBloc>().add(AuthLoginRequested(
                                        email: _emailController.text.trim(), password: _passwordController.text,
                                      ));
                                    }
                                  },
                                  child: state is AuthLoading
                                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                      : Text(l10n.login, style: const TextStyle(fontSize: 16)),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Sign up link
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(l10n.noAccount),
                  TextButton(
                    onPressed: () => context.go('/register'),
                    child: Text(
                      l10n.registerNow,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks which address to send the password reset link to. Says what is wrong
/// right there, and keeps what was typed.
class _ResetDialog extends StatefulWidget {
  final String email;
  final Future<void> Function(String email) send;
  const _ResetDialog({required this.email, required this.send});
  @override
  State<_ResetDialog> createState() => _ResetDialogState();
}

class _ResetDialogState extends State<_ResetDialog> {
  late final _email = TextEditingController(text: widget.email);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context)!;
    if (!looksLikeEmail(_email.text)) {
      setState(() => _error = l10n.errInvalidEmail);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.send(_email.text.trim()).timeout(actionTimeout);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Password reset email could not be sent: $e');
      if (mounted) {
        setState(() {
          _busy = false;
          _error = failureText(l10n, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.forgotPassword),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(l10n.forgotPasswordMessage),
        const SizedBox(height: 16),
        TextField(
          controller: _email,
          enabled: !_busy,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: InputDecoration(labelText: l10n.email, errorText: _error, errorMaxLines: 3, prefixIcon: const Icon(Icons.email_outlined)),
        ),
      ]),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: Text(l10n.cancel)),
        ElevatedButton(onPressed: _busy ? null : _send, child: Text(l10n.send)),
      ],
    );
  }
}
