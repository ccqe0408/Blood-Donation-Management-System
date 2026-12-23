import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../config/theme.dart';
import '../../../config/constants.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/cplus.dart';
import '../../../shared/failure.dart';
import '../../../shared/language_switch.dart';
import 'login_screen.dart' show looksLikeEmail;

class RegisterScreen extends StatefulWidget {
  /// The donor already has a login but registration stopped before their
  /// details were saved: ask only for what is missing.
  final bool finishing;
  const RegisterScreen({super.key, this.finishing = false});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _icController = TextEditingController();
  final _passportController = TextEditingController();

  String _idType = 'ic'; // 'ic' or 'passport'
  String? _selectedCountry;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  String get _idNumber => _idType == 'ic' ? _icController.text.trim() : _passportController.text.trim();

  /// Saves the details a stopped registration left out; the profile stream
  /// then carries the donor on.
  Future<void> _finish() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return;
    try {
      await context.read<UserRepository>().createUser(UserModel.registering(
            id: auth.userId,
            fullName: _fullNameController.text.trim(),
            idType: _idType,
            icPassport: _idNumber,
            passportCountry: _idType == 'passport' ? _selectedCountry : null,
            privacyConsentVersion: PrivacyNotice.version,
            language: Localizations.localeOf(context).languageCode,
          )).timeout(actionTimeout);
    } on IdentityTakenException {
      if (mounted) _showRegisterErrorDialog('identity-taken');
    }
  }

  String _friendlyAuthError(String raw) {
    final m = raw.toLowerCase();
    if (m.contains('identity-taken')) return AppLocalizations.of(context)!.errIdentityTaken;
    if (m.contains('email-already-in-use')) return AppLocalizations.of(context)!.errEmailInUse;
    if (m.contains('invalid-email')) return AppLocalizations.of(context)!.errInvalidEmail;
    if (m.contains('weak-password')) return AppLocalizations.of(context)!.errWeakPassword;
    if (m.contains('network')) return AppLocalizations.of(context)!.errNetwork;
    return AppLocalizations.of(context)!.errRegistration;
  }

  void _showRegisterErrorDialog(String raw) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.error_outline, color: AppTheme.error, size: 40),
        title: Text(AppLocalizations.of(context)!.registrationFailed),
        content: Text(_friendlyAuthError(raw), textAlign: TextAlign.center),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );
  }

  // The chosen ID type, in the app's brand colour.
  static const Color _selectedIdColor = AppTheme.brand;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _fullNameController.dispose();
    _icController.dispose();
    _passportController.dispose();
    super.dispose();
  }

  void _showCountryPicker() {
    final l10n = AppLocalizations.of(context)!;
    final searchController = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final query = searchController.text.toLowerCase();
            final filtered = AppConstants.countries
                .where((c) => c.toLowerCase().contains(query))
                .toList();
            return DraggableScrollableSheet(
              initialChildSize: 0.7,
              maxChildSize: 0.9,
              minChildSize: 0.5,
              expand: false,
              builder: (context, scrollController) {
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: TextField(
                        controller: searchController,
                        decoration: InputDecoration(
                          labelText: l10n.searchCountry,
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onChanged: (_) => setSheetState(() {}),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        controller: scrollController,
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final country = filtered[index];
                          return ListTile(
                            title: Text(country),
                            trailing: _selectedCountry == country
                                ? const Icon(Icons.check, color: AppTheme.primary)
                                : null,
                            onTap: () {
                              setState(() => _selectedCountry = country);
                              Navigator.pop(sheetContext);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  // Required fields use the app's own field style; the asterisk marks them.
  InputDecoration _requiredDecoration(String label, {IconData? icon, Widget? suffix}) {
    return InputDecoration(
      labelText: '$label *',
      prefixIcon: icon != null ? Icon(icon) : null,
      suffixIcon: suffix,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // The page replaces the login page, so the phone's back button would close
    // the app; send it back to the login page instead.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !widget.finishing) context.go('/login');
      },
      child: Scaffold(
      body: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthError) {
            _showRegisterErrorDialog(state.message);
          } else if (state is AuthAuthenticated && !widget.finishing) {
            context.go('/profile-setup');
          }
        },
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Gradient header
              Padding(
                padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8, left: 8, right: 8, bottom: 4),
                child: Column(
                  children: [
                    Row(children: [
                      if (widget.finishing)
                        TextButton(
                          onPressed: () => context.read<AuthBloc>().add(AuthLogoutRequested()),
                          child: Text(l10n.logout),
                        )
                      else
                        IconButton(
                          icon: const Icon(Icons.arrow_back_rounded),
                          tooltip: l10n.goBack,
                          onPressed: () => context.go('/login'),
                        ),
                      const Spacer(),
                      const LanguageSwitch(),
                    ]),
                    const BrandMark(size: 48),
                    const SizedBox(height: 16),
                    Text(widget.finishing ? l10n.finishRegistration : l10n.register,
                        textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(widget.finishing ? l10n.finishRegistrationBody : l10n.appTitle,
                          textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted)),
                    ),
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
                          // Section: Personal Info
                          Row(
                            children: [
                              const Icon(Icons.person_outline, color: AppTheme.primary, size: 20),
                              const SizedBox(width: 8),
                              Text(AppLocalizations.of(context)!.personalInfo, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                            ],
                          ),
                          const Divider(),
                          const SizedBox(height: 8),

                          // Full Name
                          TextFormField(
                            controller: _fullNameController,
                            decoration: _requiredDecoration(l10n.fullName, icon: Icons.person_outline),
                            textCapitalization: TextCapitalization.characters,
                            inputFormatters: [UpperCaseTextFormatter()],
                            validator: (v) => v == null || v.isEmpty ? AppLocalizations.of(context)!.required : null,
                          ),
                          const SizedBox(height: 16),

                          // ID Type selector
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() {
                                    _idType = 'ic';
                                    _passportController.clear();
                                    _selectedCountry = null;
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    decoration: BoxDecoration(
                                      color: _idType == 'ic' ? _selectedIdColor : AppTheme.sunken,
                                      borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
                                    ),
                                    child: Text(
                                      l10n.identityCard,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _idType == 'ic' ? Colors.white : AppTheme.ink,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() {
                                    _idType = 'passport';
                                    _icController.clear();
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    decoration: BoxDecoration(
                                      color: _idType == 'passport' ? _selectedIdColor : AppTheme.sunken,
                                      borderRadius: const BorderRadius.horizontal(right: Radius.circular(12)),
                                    ),
                                    child: Text(
                                      l10n.passport,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _idType == 'passport' ? Colors.white : AppTheme.ink,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // IC or Passport fields
                          if (_idType == 'ic')
                            TextFormField(
                              controller: _icController,
                              decoration: _requiredDecoration(l10n.icNumber, icon: Icons.credit_card),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(12),
                              ],
                              validator: (v) {
                                if (v == null || v.isEmpty) return AppLocalizations.of(context)!.required;
                                if (v.length != 12) return AppLocalizations.of(context)!.icMustBe12;
                                if (MyKad.dateOfBirth(v) == null) return AppLocalizations.of(context)!.icBadDate;
                                return null;
                              },
                            )
                          else ...[
                            GestureDetector(
                              onTap: _showCountryPicker,
                              child: AbsorbPointer(
                                child: TextFormField(
                                  decoration: _requiredDecoration(
                                    l10n.selectCountry,
                                    icon: Icons.flag_outlined,
                                    suffix: const Icon(Icons.arrow_drop_down),
                                  ),
                                  controller: TextEditingController(text: _selectedCountry ?? ''),
                                  validator: (_) => _selectedCountry == null ? AppLocalizations.of(context)!.required : null,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _passportController,
                              decoration: _requiredDecoration(l10n.passportNumber, icon: Icons.book_outlined),
                              validator: (v) => v == null || v.isEmpty ? AppLocalizations.of(context)!.required : null,
                            ),
                          ],

                          const SizedBox(height: 24),

                          if (!widget.finishing) ...[
                          // Section: Account
                          Row(
                            children: [
                              const Icon(Icons.lock_outline, color: AppTheme.primary, size: 20),
                              const SizedBox(width: 8),
                              Text(AppLocalizations.of(context)!.account, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                            ],
                          ),
                          const Divider(),
                          const SizedBox(height: 8),

                          // Email
                          TextFormField(
                            controller: _emailController,
                            decoration: _requiredDecoration(l10n.email, icon: Icons.email_outlined),
                            keyboardType: TextInputType.emailAddress,
                            validator: (v) => v == null || v.isEmpty
                                ? AppLocalizations.of(context)!.required
                                : looksLikeEmail(v) ? null : AppLocalizations.of(context)!.errInvalidEmail,
                          ),
                          const SizedBox(height: 16),

                          // Password
                          TextFormField(
                            controller: _passwordController,
                            decoration: _requiredDecoration(l10n.password, icon: Icons.lock_outline, suffix: IconButton(
                              icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                            )),
                            obscureText: _obscurePassword,
                            validator: (v) => isStrongPassword(v ?? '') ? null : AppLocalizations.of(context)!.passwordRule,
                          ),
                          const SizedBox(height: 12),

                          // Confirm Password
                          TextFormField(
                            controller: _confirmPasswordController,
                            decoration: _requiredDecoration(l10n.confirmPassword, icon: Icons.lock_outline, suffix: IconButton(
                              icon: Icon(_obscureConfirm ? Icons.visibility_off : Icons.visibility),
                              onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                            )),
                            obscureText: _obscureConfirm,
                            validator: (v) {
                              if (v == null || v.isEmpty) return AppLocalizations.of(context)!.required;
                              if (v != _passwordController.text) return l10n.passwordsDoNotMatch;
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          ],

                          // Consent under the PDPA, health details included
                          FormField<bool>(
                            initialValue: false,
                            validator: (v) => v == true ? null : l10n.privacyAgreeRequired,
                            builder: (field) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Checkbox(value: field.value, onChanged: (v) => field.didChange(v ?? false)),
                                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  const SizedBox(height: 12),
                                  Text(l10n.privacyAgree, style: const TextStyle(fontSize: 13)),
                                  TextButton(
                                    style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                                    onPressed: () => context.push('/privacy'),
                                    child: Text(l10n.readPrivacyNotice),
                                  ),
                                ])),
                              ]),
                              if (field.hasError)
                                Padding(
                                  padding: const EdgeInsets.only(left: 12),
                                  child: Text(field.errorText!, style: const TextStyle(color: AppTheme.error, fontSize: 12)),
                                ),
                            ]),
                          ),
                          const SizedBox(height: 16),

                          if (widget.finishing)
                            ActionButton(label: l10n.save, onPressed: _finish)
                          else
                          BlocBuilder<AuthBloc, AuthState>(
                            builder: (context, state) {
                              return SizedBox(
                                height: 48,
                                child: ElevatedButton(
                                  onPressed: state is AuthLoading ? null : () {
                                    if (_formKey.currentState!.validate()) {

                                      context.read<AuthBloc>().add(AuthRegisterRequested(
                                        email: _emailController.text.trim(),
                                        password: _passwordController.text,
                                        fullName: _fullNameController.text.trim(),
                                        idType: _idType,
                                        icPassport: _idNumber,
                                        language: Localizations.localeOf(context).languageCode,
                                        passportCountry: _idType == 'passport' ? _selectedCountry : null,
                                        privacyConsentVersion: PrivacyNotice.version,
                                      ));
                                    }
                                  },
                                  child: state is AuthLoading
                                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                      : Text(l10n.register, style: const TextStyle(fontSize: 16)),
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

              // Already have account link
              if (!widget.finishing)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(l10n.alreadyHaveAccount),
                  TextButton(
                    onPressed: () => context.go('/login'),
                    child: Text(
                      l10n.login,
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
    ),
    );
  }
}

/// At least 8 characters, with a letter and a number.
bool isStrongPassword(String v) =>
    v.length >= 8 && RegExp(r'[A-Za-z]').hasMatch(v) && RegExp(r'\d').hasMatch(v);

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}
