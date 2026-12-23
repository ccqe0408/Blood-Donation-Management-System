import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../models/malaysia_postcode.dart';
import '../../../shared/malaysian_mobile.dart';
import '../../../config/theme.dart';
import '../../../config/constants.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/weight_field.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/failure.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});
  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mobileController = TextEditingController();
  final _addressLine1Controller = TextEditingController();
  final _addressLine2Controller = TextEditingController();
  final _postcodeController = TextEditingController();
  final _cityController = TextEditingController();
  final _weightController = TextEditingController();

  String? _selectedBloodType;
  String? _selectedRace;
  String? _selectedState;
  /// The state was picked from the postcode, so a new postcode may change it.
  bool _stateFromPostcode = false;
  String _selectedCountryCode = '+60';

  DateTime? _selectedDob;
  bool _dobFromIc = false;

  bool _isSaving = false;

  static const List<Map<String, String>> _countryCodes = [
    {'code': '+60', 'country': 'MY'},
    {'code': '+65', 'country': 'SG'},
    {'code': '+62', 'country': 'ID'},
    {'code': '+66', 'country': 'TH'},
    {'code': '+63', 'country': 'PH'},
    {'code': '+84', 'country': 'VN'},
    {'code': '+91', 'country': 'IN'},
    {'code': '+86', 'country': 'CN'},
    {'code': '+81', 'country': 'JP'},
    {'code': '+82', 'country': 'KR'},
    {'code': '+44', 'country': 'UK'},
    {'code': '+1', 'country': 'US'},
    {'code': '+61', 'country': 'AU'},
    {'code': '+673', 'country': 'BN'},
    {'code': '+95', 'country': 'MM'},
    {'code': '+855', 'country': 'KH'},
    {'code': '+856', 'country': 'LA'},
  ];

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return;
    context.read<UserRepository>().getUser(auth.userId).then((user) {
      if (!mounted || user == null || !user.dateOfBirthFromIc) return;
      setState(() {
        _selectedDob = user.dateOfBirth;
        _dobFromIc = true;
      });
    }).catchError((_) {});
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDob ?? DateTime(now.year - 20),
      firstDate: DateTime(1920),
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked != null) {
      setState(() => _selectedDob = picked);
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDob == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.selectDateOfBirth), backgroundColor: AppTheme.error),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final authState = context.read<AuthBloc>().state as AuthAuthenticated;
      final userRepo = context.read<UserRepository>();

      final data = <String, dynamic>{
        'mobile': '$_selectedCountryCode${_selectedCountryCode == '+60' ? malaysianMobile(_mobileController.text) ?? _mobileController.text.trim() : _mobileController.text.trim()}',
        'profileCompleted': true,
        'weightKg': int.parse(_weightController.text),
      };

      if (_selectedDob != null) {
        data['dateOfBirth'] = _selectedDob;
      }
      if (_selectedBloodType != null) {
        data['bloodType'] = _selectedBloodType;
      }
      if (_selectedRace != null) {
        data['race'] = _selectedRace;
      }
      if (_addressLine1Controller.text.trim().isNotEmpty) {
        data['addressLine1'] = _addressLine1Controller.text.trim();
      }
      if (_addressLine2Controller.text.trim().isNotEmpty) {
        data['addressLine2'] = _addressLine2Controller.text.trim();
      }
      if (_postcodeController.text.trim().isNotEmpty) {
        data['postcode'] = _postcodeController.text.trim();
      }
      if (_cityController.text.trim().isNotEmpty) {
        data['city'] = _cityController.text.trim();
      }
      if (_selectedState != null) {
        data['state'] = _selectedState;
      }

      await userRepo.updateUser(authState.userId, data).timeout(actionTimeout);

      if (mounted) {
        context.go('/home');
      }
    } catch (e) {
      if (mounted) {
        showFailure(context, e, onRetry: _saveProfile);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Fills in the state from a complete postcode, unless the donor chose one.
  void _statePostcode(String postcode) {
    final state = MalaysiaPostcode.stateOf(postcode);
    if (state == null || (_selectedState != null && !_stateFromPostcode)) return;
    setState(() {
      _selectedState = state;
      _stateFromPostcode = true;
    });
  }

  @override
  void dispose() {
    _mobileController.dispose();
    _addressLine1Controller.dispose();
    _addressLine2Controller.dispose();
    _postcodeController.dispose();
    _cityController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.completeProfile),
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: _isSaving ? null : () => context.read<AuthBloc>().add(AuthLogoutRequested()),
            child: Text(l10n.logout),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.completeProfileMessage,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 24),

              // Mobile Number - required, with country code
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 120,
                    child: DropdownButtonFormField<String>(
                      decoration: const InputDecoration(
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      ),
                      initialValue: _selectedCountryCode,
                      items: _countryCodes.map((c) => DropdownMenuItem(
                        value: c['code'],
                        child: Text('${c['code']} ${c['country']}', style: const TextStyle(fontSize: 13)),
                      )).toList(),
                      onChanged: (v) => setState(() => _selectedCountryCode = v ?? '+60'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _mobileController,
                      decoration: InputDecoration(
                        labelText: '${l10n.mobile} *',
                        errorMaxLines: 2,
                      ),
                      keyboardType: TextInputType.phone,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) => v == null || v.isEmpty
                          ? AppLocalizations.of(context)!.required
                          : _selectedCountryCode == '+60' && malaysianMobile(v) == null ? AppLocalizations.of(context)!.mobileInvalid : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Date of Birth - read from the IC for MyKad holders, else picked
              InkWell(
                onTap: _dobFromIc ? null : _pickDateOfBirth,
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: l10n.dateOfBirth,
                    prefixIcon: const Icon(Icons.cake_outlined),
                    suffixIcon: Icon(_dobFromIc ? Icons.lock_outline : Icons.calendar_today),
                    helperText: _dobFromIc ? l10n.dobFromIc : null,
                  ),
                  child: Text(
                    _selectedDob != null
                        ? '${_selectedDob!.day}/${_selectedDob!.month}/${_selectedDob!.year}'
                        : l10n.tapToSelect,
                    style: TextStyle(
                      color: _selectedDob != null ? null : Theme.of(context).hintColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Weight - PDN takes donors of 45 kg and over
              TextFormField(
                controller: _weightController,
                decoration: InputDecoration(
                  labelText: '${l10n.weightKg} *',
                  prefixIcon: const Icon(Icons.monitor_weight_outlined),
                  suffixText: 'kg',
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                validator: (v) => validateWeight(context, v, required: true),
              ),
              const SizedBox(height: 16),

              // Blood Type - with Unknown
              DropdownButtonFormField<String>(
                decoration: InputDecoration(
                  labelText: l10n.bloodType,
                  prefixIcon: const Icon(Icons.bloodtype_outlined),
                  helperText: _selectedBloodType == 'Unknown' ? l10n.unknownBloodTypeNote : null,
                  helperMaxLines: 3,
                ),
                initialValue: _selectedBloodType,
                items: AppConstants.bloodTypes.map((t) => DropdownMenuItem(value: t, child: Text(t == 'Unknown' ? l10n.unknownBloodType : t))).toList(),
                onChanged: (v) => setState(() => _selectedBloodType = v),
                // Emergency alerts match on blood type, so a donor without one is never reached.
                validator: (v) => v == null || v.isEmpty ? AppLocalizations.of(context)!.required : null,
              ),
              const SizedBox(height: 16),

              // Race - dropdown
              DropdownButtonFormField<String>(
                decoration: InputDecoration(
                  labelText: l10n.race,
                  prefixIcon: const Icon(Icons.people_outline),
                ),
                initialValue: _selectedRace,
                items: AppConstants.races.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                onChanged: (v) => setState(() => _selectedRace = v),
              ),
              const SizedBox(height: 24),

              // Address section
              Text(l10n.address, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              TextFormField(
                controller: _addressLine1Controller,
                decoration: InputDecoration(
                  labelText: l10n.addressLine1,
                  prefixIcon: const Icon(Icons.location_on_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressLine2Controller,
                decoration: InputDecoration(labelText: l10n.addressLine2),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _postcodeController,
                      decoration: InputDecoration(labelText: l10n.postcode),
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(5),
                      ],
                      onChanged: _statePostcode,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _cityController,
                      decoration: InputDecoration(labelText: l10n.city),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                decoration: InputDecoration(labelText: l10n.state),
                key: ValueKey(_selectedState),
                initialValue: _selectedState,
                items: AppConstants.malaysiaStates.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                onChanged: (v) => setState(() {
                  _selectedState = v;
                  _stateFromPostcode = false;
                }),
              ),
              const SizedBox(height: 32),

              // Save button
              ElevatedButton(
                onPressed: _isSaving ? null : _saveProfile,
                child: _isSaving
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(l10n.save),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
