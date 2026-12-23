import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../models/malaysia_postcode.dart';
import '../../../shared/malaysian_mobile.dart';
import '../../../config/theme.dart';
import '../../../config/constants.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/weight_field.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/failure.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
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
  bool _isSaving = false;
  bool _initialized = false;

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

  /// Match a stored value (possibly different case) to the canonical list item.
  String? _matchValue(String stored, List<String> options) {
    if (stored.isEmpty) return null;
    // Exact match first
    if (options.contains(stored)) return stored;
    // Case-insensitive match
    for (final option in options) {
      if (option.toLowerCase() == stored.toLowerCase()) return option;
    }
    return null;
  }

  /// Once a donation has been recorded, or the blood bank confirmed the blood
  /// type from a lab result, only an admin should correct it.
  bool _bloodTypeLocked = false;
  bool _bloodTypeConfirmed = false;
  bool _dobFromIc = false;

  void _initFromUser(UserModel user) {
    if (_initialized) return;
    _initialized = true;
    _bloodTypeConfirmed = user.bloodTypeConfirmed;
    if (_bloodTypeConfirmed) _bloodTypeLocked = true;
    context.read<DonationRepository>().getLatestDonation(user.id).then((latest) {
      if (mounted && latest != null) setState(() => _bloodTypeLocked = true);
    }, onError: (Object e) => debugPrint('Edit profile: latest donation could not be read: $e'));

    // Parse mobile to extract country code and number
    final mobile = user.mobile;
    if (mobile.isNotEmpty) {
      for (final cc in _countryCodes) {
        if (mobile.startsWith(cc['code']!)) {
          _selectedCountryCode = cc['code']!;
          _mobileController.text = mobile.substring(cc['code']!.length);
          break;
        }
      }
      if (_mobileController.text.isEmpty) {
        _mobileController.text = mobile;
      }
    }

    _selectedDob = user.dateOfBirth;
    _dobFromIc = user.dateOfBirthFromIc;
    _weightController.text = user.weightKg?.toString() ?? '';
    _selectedBloodType = _matchValue(user.bloodType, AppConstants.bloodTypes);
    _selectedRace = _matchValue(user.race, AppConstants.races);
    _addressLine1Controller.text = user.addressLine1;
    _addressLine2Controller.text = user.addressLine2;
    _postcodeController.text = user.postcode;
    _cityController.text = user.city;
    // Some accounts hold the Malay name of the state.
    _selectedState = _matchValue(user.state == 'Pulau Pinang' ? 'Penang' : user.state, AppConstants.malaysiaStates);
    // A state that matches the saved postcode follows the postcode if it changes,
    // so a donor who moves only has to type the new one.
    _stateFromPostcode = _selectedState != null && _selectedState == MalaysiaPostcode.stateOf(user.postcode);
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

    setState(() => _isSaving = true);

    try {
      final authState = context.read<AuthBloc>().state as AuthAuthenticated;
      final userRepo = context.read<UserRepository>();

      final data = <String, dynamic>{
        'mobile': '$_selectedCountryCode${_selectedCountryCode == '+60' ? malaysianMobile(_mobileController.text) ?? _mobileController.text.trim() : _mobileController.text.trim()}',
        'race': _selectedRace ?? '',
        'addressLine1': _addressLine1Controller.text.trim(),
        'addressLine2': _addressLine2Controller.text.trim(),
        'postcode': _postcodeController.text.trim(),
        'city': _cityController.text.trim(),
        'state': _selectedState ?? '',
        'weightKg': int.tryParse(_weightController.text),
      };

      if (_selectedDob != null) {
        data['dateOfBirth'] = _selectedDob;
      }
      // A locked blood type is left as stored: sending it back could change its
      // spelling, and the rules refuse any change once the blood bank confirmed it.
      if (!_bloodTypeLocked) data['bloodType'] = _selectedBloodType ?? '';

      await userRepo.updateUser(authState.userId, data).timeout(actionTimeout);

      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.profileUpdated), backgroundColor: AppTheme.ok),
        );
        context.pop();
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
    final authState = context.read<AuthBloc>().state as AuthAuthenticated;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.editProfile)),
      body: LiveData<UserModel?>(
        create: () => context.read<UserRepository>().userStream(authState.userId),
        builder: (context, user) {
          if (user == null) return const SizedBox.shrink();
          _initFromUser(user);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                          decoration: InputDecoration(labelText: '${l10n.mobile} *', errorMaxLines: 2),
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
                      labelText: l10n.weightKg,
                      prefixIcon: const Icon(Icons.monitor_weight_outlined),
                      suffixText: 'kg',
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                    validator: (v) => validateWeight(context, v, required: false),
                  ),
                  const SizedBox(height: 16),

                  // Blood Type
                  DropdownButtonFormField<String>(
                    decoration: InputDecoration(
                      labelText: l10n.bloodType,
                      prefixIcon: const Icon(Icons.bloodtype_outlined),
                      helperText: _bloodTypeConfirmed
                          ? AppLocalizations.of(context)!.bloodTypeConfirmedByBank
                          : _bloodTypeLocked
                              ? AppLocalizations.of(context)!.bloodTypeLocked
                              : _selectedBloodType == 'Unknown' ? l10n.unknownBloodTypeNote : l10n.selfReported,
                      helperMaxLines: 3,
                      suffixIcon: _bloodTypeConfirmed ? const Icon(Icons.verified, color: AppTheme.ok) : null,
                    ),
                    initialValue: _selectedBloodType,
                    items: AppConstants.bloodTypes.map((t) => DropdownMenuItem(value: t, child: Text(t == 'Unknown' ? l10n.unknownBloodType : t))).toList(),
                    onChanged: _bloodTypeLocked ? null : (v) => setState(() => _selectedBloodType = v),
                    // Emergency alerts match on blood type, so a donor without one is never reached.
                    validator: (v) => !_bloodTypeLocked && (v == null || v.isEmpty) ? AppLocalizations.of(context)!.required : null,
                  ),
                  const SizedBox(height: 16),

                  // Race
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
          );
        },
      ),
    );
  }
}
