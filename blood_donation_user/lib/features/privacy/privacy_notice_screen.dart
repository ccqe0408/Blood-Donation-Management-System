import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../../repositories/repositories.dart';
import '../../shared/failure.dart';
import '../auth/bloc/auth_bloc.dart';
import '../auth/bloc/auth_event.dart';
import '../auth/bloc/auth_state.dart';

/// The privacy notice, readable in Malay or English whatever the app's
/// language. With [asking], a signed-in donor who has not agreed to this
/// version must agree, or sign out, before using the app.
class PrivacyNoticeScreen extends StatefulWidget {
  final bool asking;
  const PrivacyNoticeScreen({super.key, this.asking = false});

  @override
  State<PrivacyNoticeScreen> createState() => _PrivacyNoticeScreenState();
}

class _PrivacyNoticeScreenState extends State<PrivacyNoticeScreen> {
  String? _language;
  bool _agreed = false;
  bool _saving = false;

  /// The blood bank's own address once the web console's setting is read.
  String _email = PrivacyNotice.contactEmail;
  StreamSubscription<BloodBankContact>? _contact;

  @override
  void initState() {
    super.initState();
    _contact = context.read<ContactRepository>().contactStream().listen(
      (c) => setState(() => _email = c.email),
      onError: (Object e) => debugPrint('Privacy notice: the contact email could not be read: $e'),
    );
  }

  @override
  void dispose() {
    _contact?.cancel();
    super.dispose();
  }

  Future<void> _accept() async {
    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return;
    setState(() => _saving = true);
    try {
      // The profile stream then carries the donor on into the app.
      await context.read<UserRepository>().acceptPrivacyNotice(auth.userId).timeout(actionTimeout);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showFailure(context, e, onRetry: _accept);
    }
  }

  Future<void> _decline() async {
    final l10n = AppLocalizations.of(context)!;
    final signOut = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.privacyDecline),
        content: Text(l10n.privacyDeclineMessage),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.logout, style: const TextStyle(color: AppTheme.error))),
        ],
      ),
    );
    if (signOut == true && mounted) context.read<AuthBloc>().add(AuthLogoutRequested());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final language = _language ?? Localizations.localeOf(context).languageCode;
    final sections = PrivacyNotice.sections(language, email: _email);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.privacyNotice),
        automaticallyImplyLeading: !widget.asking,
        actions: [
          TextButton(
            onPressed: () => setState(() => _language = language == 'ms' ? 'en' : 'ms'),
            child: Text(language == 'ms' ? 'English' : 'Bahasa Melayu'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          if (widget.asking)
            Container(
              width: double.infinity,
              color: AppTheme.waitSoft,
              padding: const EdgeInsets.all(16),
              child: Text(l10n.privacyPleaseAgree, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(l10n.privacyVersion(PrivacyNotice.version), style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                for (final s in sections) ...[
                  const SizedBox(height: 16),
                  Text(s.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                  const SizedBox(height: 6),
                  Text(s.body, style: const TextStyle(height: 1.4)),
                ],
              ],
            ),
          ),
          if (widget.asking)
            Material(
              elevation: 8,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 16, 12),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  CheckboxListTile(
                    value: _agreed,
                    onChanged: _saving ? null : (v) => setState(() => _agreed = v ?? false),
                    title: Text(l10n.privacyAgree, style: const TextStyle(fontSize: 13)),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                  Row(children: [
                    TextButton(onPressed: _saving ? null : _decline, child: Text(l10n.privacyDecline)),
                    const Spacer(),
                    ElevatedButton(
                      onPressed: _agreed && !_saving ? _accept : null,
                      child: _saving
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(l10n.privacyAccept),
                    ),
                  ]),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}
