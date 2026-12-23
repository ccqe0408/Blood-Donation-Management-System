import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../shared/cplus.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/errors.dart';
import '../../../config/theme.dart';
import '../../../repositories/repositories.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});
  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    // Signed out by the app itself (account switched off, phone put away).
    final state = context.read<AuthBloc>().state;
    if (state is AuthError) _errorMessage = state.message;
  }

  @override
  void dispose() { _emailController.dispose(); _passwordController.dispose(); super.dispose(); }

  /// Any admin, super admins included, can ask for a reset link here; it only
  /// goes to the account's own inbox. Nothing is looked up first (staff are
  /// not signed in yet, so the rules would refuse it), and an unknown email
  /// gets the same answer as a known one, so no one can learn which emails
  /// have accounts.
  void _showForgotPasswordDialog() {
    final resetEmailController = TextEditingController(text: _emailController.text.trim());
    final adminRepo = context.read<AdminRepository>();
    showDialog(
      context: context,
      builder: (dialogContext) {
        bool busy = false;
        String? error;
        String? sentTo;
        return StatefulBuilder(builder: (dialogContext, setDialogState) {
          if (sentTo != null) {
            return AlertDialog(
              title: const Text('Check your email'),
              content: Text('If $sentTo belongs to an admin account, a reset link is on its way. '
                  'It can take a few minutes; check the spam folder too.'),
              actions: [
                ElevatedButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Done')),
              ],
            );
          }
          Future<void> send() async {
            final email = resetEmailController.text.trim();
            if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
              setDialogState(() => error = 'Enter a valid email address.');
              return;
            }
            setDialogState(() { busy = true; error = null; });
            try {
              await adminRepo.resetAdminPassword(email);
              setDialogState(() { busy = false; sentTo = email; });
            } on FirebaseAuthException catch (e) {
              if (e.code == 'user-not-found') {
                setDialogState(() { busy = false; sentTo = email; });
              } else {
                setDialogState(() {
                  busy = false;
                  error = e.code == 'invalid-email' ? 'Enter a valid email address.' : friendlyError(e);
                });
              }
            } catch (e) {
              setDialogState(() { busy = false; error = friendlyError(e); });
            }
          }

          return AlertDialog(
            title: const Text('Reset your password'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Enter the email you sign in with. We'll send a link to choose a new password."),
                const SizedBox(height: 16),
                TextField(
                  controller: resetEmailController,
                  decoration: InputDecoration(
                    labelText: 'Email',
                    prefixIcon: const Icon(Icons.email_outlined),
                    errorText: error,
                    errorMaxLines: 3,
                  ),
                  keyboardType: TextInputType.emailAddress,
                  autofocus: resetEmailController.text.isEmpty,
                  onSubmitted: busy ? null : (_) => send(),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: busy ? null : send,
                child: busy
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Send reset link'),
              ),
            ],
          );
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthError) {
            setState(() => _errorMessage = state.message);
          } else if (state is AuthLoading) {
            setState(() {
              _errorMessage = null;
            });
          }
        },
        child: SingleChildScrollView(
          child: Column(
            children: [

              // Brand header on the ground colour (DESIGN.md: no red bars).
              Padding(
                padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 48, bottom: 8),
                child: Column(
                  children: [
                    const BrandMark(size: 52),
                    const SizedBox(height: 18),
                    Text('Blood Donation', style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 6),
                    Text('Admin app', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted)),
                  ],
                ),
              ),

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
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                            keyboardType: TextInputType.emailAddress,
                            validator: (v) {
                              if (v == null || v.isEmpty) return 'Required';
                              if (!v.contains('@')) return 'Enter a valid email address';
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _passwordController,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                              ),
                            ),
                            obscureText: _obscurePassword,
                            validator: (v) => v == null || v.isEmpty ? 'Required' : null,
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
                              child: const Text('Forgot password?'),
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
                                      context.read<AuthBloc>().add(AuthLoginRequested(email: _emailController.text.trim(), password: _passwordController.text));
                                    }
                                  },
                                  child: state is AuthLoading
                                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                      : const Text('Sign in', style: TextStyle(fontSize: 16)),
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
            ],
          ),
        ),
      ),
    );
  }
}
