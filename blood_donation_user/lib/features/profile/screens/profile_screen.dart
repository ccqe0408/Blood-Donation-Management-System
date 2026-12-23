import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../config/app_scope.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_event.dart';
import '../../../features/auth/bloc/auth_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/cplus.dart';
import '../../../shared/failure.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final authState = context.read<AuthBloc>().state as AuthAuthenticated;

    return LiveData<UserModel?>(
      create: () => context.read<UserRepository>().userStream(authState.userId),
      watch: authState.userId,
      builder: (context, user) {
        if (user == null) return const SizedBox.shrink();
        final users = context.read<UserRepository>();
        void setReminders(bool on) => runAction(context, () => users.updateReminders(authState.userId, on));
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Header: the screen's one dark card
            HeroCard(
              padding: const EdgeInsets.all(22),
              child: Row(children: [
                InitialsAvatar(name: user.fullName, size: 56, onNight: true),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(user.fullName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500, letterSpacing: -0.3, color: Colors.white)),
                    const SizedBox(height: 4),
                    if (user.bloodNo != null)
                      Text(user.bloodNo!, style: const TextStyle(fontSize: 13, color: AppTheme.nightMuted, fontFeatures: [FontFeature.tabularFigures()])),
                    const SizedBox(height: 10),
                    Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      BloodTypeTag(user.bloodType, onNight: true, height: 26),
                      if (user.bloodTypeConfirmed)
                        StatusChip(label: l10n.confirmedByBloodBank, tone: ChipTone.ok, onNight: true)
                      else if (user.bloodType.isNotEmpty && user.bloodType != 'Unknown')
                        StatusChip(label: l10n.selfReported, onNight: true),
                    ]),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 18),

            // What donors open most comes straight after the header.
            _MenuGroup(children: [
              _MenuItem(icon: Icons.history_rounded, label: l10n.donationHistory, onTap: () => context.push('/profile/donations')),
              _MenuItem(icon: Icons.bookmark_border_rounded, label: l10n.myBookings, onTap: () => context.push('/profile/bookings')),
              _MenuItem(icon: Icons.qr_code_2_rounded, label: l10n.myQrCode, onTap: () => context.push('/profile/qr')),
              _MenuItem(icon: Icons.lightbulb_outline_rounded, label: l10n.donationTips, onTap: () => context.push('/profile/tips')),
              _MenuItem(icon: Icons.menu_book_outlined, label: l10n.appGuide, onTap: () => context.push('/profile/guide')),
            ]),
            const SizedBox(height: 18),

            // Personal details. Blood type lives in the header, so not here.
            CPlusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(l10n.personalInfo, action: l10n.editProfile, onAction: () => context.push('/profile/edit')),
                  _ProfileDetail(icon: Icons.person_outline_rounded, label: l10n.fullName, value: user.fullName),
                  if (user.icPassport.isNotEmpty)
                    _ProfileDetail(icon: Icons.badge_outlined, label: user.idType == 'passport' ? l10n.passportNumber : l10n.icNumber, value: user.maskedId),
                  if (user.mobile.isNotEmpty)
                    _ProfileDetail(icon: Icons.phone, label: l10n.mobile, value: user.mobile),
                  if (user.dateOfBirth != null)
                    _ProfileDetail(icon: Icons.cake_outlined, label: l10n.dateOfBirth, value: DateFormat('dd/MM/yyyy').format(user.dateOfBirth!)),
                  if (user.race.isNotEmpty)
                    _ProfileDetail(icon: Icons.people_outline, label: l10n.race, value: user.race),
                  if (_hasAddress(user))
                    _ProfileDetail(icon: Icons.location_on_outlined, label: l10n.address, value: _formatAddress(user)),
                  if (user.mobile.isEmpty && user.dateOfBirth == null && user.race.isEmpty && !_hasAddress(user))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(children: [
                        const Icon(Icons.info_outline, color: AppTheme.muted, size: 18),
                        const SizedBox(width: 8),
                        Expanded(child: Text(l10n.completeProfileMessage, style: const TextStyle(color: AppTheme.muted, fontSize: 13))),
                      ]),
                    ),
                  const SizedBox(height: 4),
                  InkWell(
                    onTap: () => context.push('/profile/help'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(l10n.nameWrongNote, style: const TextStyle(fontSize: 13, color: AppTheme.brand)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _MenuGroup(children: [
              _MenuItem(icon: Icons.alarm_rounded, label: l10n.donationReminders, subtitle: l10n.donationRemindersDesc,
                trailing: Switch(
                  value: user.remindersEnabled,
                  onChanged: setReminders,
                ),
                onTap: () => setReminders(!user.remindersEnabled)),
              if (user.remindersEnabled) const _RemindersOff(),
              _MenuItem(icon: Icons.manage_accounts_outlined, label: l10n.accountSettings, onTap: () => context.push('/profile/account')),
              _MenuItem(icon: Icons.support_agent_rounded, label: l10n.helpContact, onTap: () => context.push('/profile/help')),
              _MenuItem(icon: Icons.privacy_tip_outlined, label: l10n.privacyNotice, onTap: () => context.push('/privacy')),
              _MenuItem(icon: Icons.translate_rounded, label: l10n.language,
                trailing: Text(user.language == 'ms' ? l10n.malay : l10n.english, style: Theme.of(context).textTheme.bodyMedium),
                onTap: () => runAction(context, () => users.updateLanguage(authState.userId, user.language == 'ms' ? 'en' : 'ms'))),
            ]),
            const SizedBox(height: 24),
            SizedBox(width: double.infinity, child: OutlinedButton.icon(
              onPressed: () {
                final auth = context.read<AuthBloc>();
                confirmAction(
                  context,
                  title: l10n.signOutQuestion,
                  message: l10n.signOutMessage,
                  confirmLabel: l10n.logout,
                  action: () async => auth.add(AuthLogoutRequested()),
                );
              },
              icon: const Icon(Icons.logout_rounded, size: 20),
              label: Text(l10n.logout),
            )),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: TextButton.icon(
              onPressed: () => _showDeleteAccountDialog(context, authState.userId),
              icon: const Icon(Icons.delete_forever, color: AppTheme.error),
              label: Text(AppLocalizations.of(context)!.deleteAccount, style: const TextStyle(color: AppTheme.error)),
            )),
          ]),
        );
      },
    );
  }

  void _showDeleteAccountDialog(BuildContext context, String userId) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _DeleteAccountDialog(userId: userId),
      );

  bool _hasAddress(UserModel user) {
    return user.addressLine1.isNotEmpty || user.city.isNotEmpty || user.state.isNotEmpty;
  }

  String _formatAddress(UserModel user) {
    final parts = <String>[];
    if (user.addressLine1.isNotEmpty) parts.add(user.addressLine1);
    if (user.addressLine2.isNotEmpty) parts.add(user.addressLine2);
    final cityLine = <String>[];
    if (user.postcode.isNotEmpty) cityLine.add(user.postcode);
    if (user.city.isNotEmpty) cityLine.add(user.city);
    if (cityLine.isNotEmpty) parts.add(cityLine.join(' '));
    if (user.state.isNotEmpty) parts.add(user.state);
    return parts.join(', ');
  }
}

class _ProfileDetail extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _ProfileDetail({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppTheme.textSecondary),
          const SizedBox(width: 10),
          SizedBox(
            width: 100,
            child: Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 14)),
          ),
        ],
      ),
    );
  }
}

/// A group of menu rows in one white card, separated by hairlines.
class _MenuGroup extends StatelessWidget {
  final List<Widget> children;
  const _MenuGroup({required this.children});

  @override
  Widget build(BuildContext context) {
    return CPlusCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(indent: 56),
          children[i],
        ],
      ]),
    );
  }
}

class _MenuItem extends StatelessWidget {
  final IconData icon; final String label; final String? subtitle; final VoidCallback onTap; final Widget? trailing;
  const _MenuItem({required this.icon, required this.label, this.subtitle, required this.onTap, this.trailing});
  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppTheme.inkSecondary), title: Text(label),
      subtitle: subtitle == null ? null : Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
      trailing: trailing ?? const Icon(Icons.chevron_right_rounded, color: AppTheme.muted, size: 20), onTap: onTap,
    );
  }
}

/// Under the reminder switch when the phone itself blocks notifications: the
/// switch alone would look on while nothing ever appears.
class _RemindersOff extends StatefulWidget {
  const _RemindersOff();
  @override
  State<_RemindersOff> createState() => _RemindersOffState();
}

class _RemindersOffState extends State<_RemindersOff> with WidgetsBindingObserver {
  bool _allowed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the phone's settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final reminders = AppScope.maybeOf(context)?.reminders;
    if (reminders == null) return;
    try {
      final allowed = await reminders.allowed();
      if (mounted) setState(() => _allowed = allowed);
    } catch (e) {
      debugPrint('Profile: notification permission could not be read: $e');
    }
  }

  Future<void> _turnOn() async {
    // A phone that has not been asked yet can still ask; after a refusal only
    // its settings can turn notifications on.
    final reminders = AppScope.maybeOf(context)?.reminders;
    if (reminders == null || await reminders.request()) return _check();
    await Geolocator.openAppSettings();
  }

  @override
  Widget build(BuildContext context) {
    if (_allowed) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(56, 8, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l10n.remindersOff, style: const TextStyle(fontSize: 13, color: AppTheme.wait)),
        TextButton(style: TextButton.styleFrom(padding: EdgeInsets.zero), onPressed: _turnOn, child: Text(l10n.openSettings)),
      ]),
    );
  }
}

/// Checks the password, then removes what the donor holds, their profile and
/// their sign-in, in that order. The profile page behind it goes as soon as
/// the profile does, so nothing here may lean on that page.
class _DeleteAccountDialog extends StatefulWidget {
  final String userId;
  const _DeleteAccountDialog({required this.userId});
  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _hidden = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context)!;
    if (_password.text.isEmpty) {
      setState(() => _error = l10n.enterPasswordToConfirm);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final session = AppScope.maybeOf(context)?.session;
    final auth = context.read<AuthRepository>();
    final users = context.read<UserRepository>();
    final bookings = context.read<BookingRepository>();
    final appeals = context.read<AppealRepository>();
    final authBloc = context.read<AuthBloc>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await auth.reauthenticate(_password.text).timeout(actionTimeout);
      session?.closingAccount = true;
      await bookings.cancelActiveBookings(widget.userId).timeout(actionTimeout);
      await appeals.withdrawOpenPledges(widget.userId).timeout(actionTimeout);
      await users.deleteUser(widget.userId).timeout(actionTimeout);
      await auth.deleteCurrentUser().timeout(actionTimeout);
      if (mounted) navigator.pop();
      authBloc.add(AuthLogoutRequested());
      messenger.showSnackBar(SnackBar(content: Text(l10n.accountDeleted), backgroundColor: AppTheme.ok));
    } catch (e) {
      debugPrint('Account could not be deleted: $e');
      session?.closingAccount = false;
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
      icon: const Icon(Icons.warning_amber_rounded, color: AppTheme.error, size: 40),
      title: Text(l10n.deleteAccountQuestion),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.deleteAccountWarning, style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: _hidden,
            enabled: !_busy,
            decoration: InputDecoration(
              labelText: l10n.confirmWithPassword,
              errorText: _error,
              errorMaxLines: 3,
              isDense: true,
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(_hidden ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _hidden = !_hidden),
              ),
            ),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(l10n.cancel)),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
          onPressed: _busy ? null : _delete,
          child: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(l10n.delete),
        ),
      ],
    );
  }
}
