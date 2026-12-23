import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../config/constants.dart';
import '../../../config/theme.dart';
import '../../../shared/cplus.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';
import '../../auth/bloc/auth_state.dart';

/// Who is signed in, and signing out. Creating and editing events and managing
/// admin accounts are back-office tasks that live on the web console.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  Future<void> _openConsole(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final opened = await launchUrl(Uri.parse(AppConstants.webConsoleUrl), mode: LaunchMode.externalApplication).catchError((Object _) => false);
    if (!opened) messenger.showSnackBar(const SnackBar(content: Text('Could not open the browser. Type the address on a computer.')));
  }

  Future<void> _signOut(BuildContext context, String name) async {
    final auth = context.read<AuthBloc>();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Sign out?'),
      content: Text('$name will be signed out on this phone. Anything typed but not saved is lost.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Stay signed in')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sign out')),
      ],
    ));
    if (ok == true) auth.add(const AuthLogoutRequested());
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    final name = auth.name.isEmpty ? auth.email : auth.name;
    final role = switch (auth.role) { 'super_admin' => 'Super admin', 'staff' => 'Staff', _ => 'Admin' };
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      HeroCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Signed in as', style: TextStyle(fontSize: 13, color: AppTheme.nightMuted)),
        const SizedBox(height: 12),
        Row(children: [
          InitialsAvatar(name: name, size: 52, onNight: true),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500, letterSpacing: -0.4, color: Colors.white)),
            if (auth.name.isNotEmpty) Text(auth.email, style: const TextStyle(fontSize: 14, color: AppTheme.nightMuted)),
          ])),
        ]),
        const SizedBox(height: 14),
        StatusChip(label: role, onNight: true),
        const SizedBox(height: 14),
        const Text('Not you? Sign out before recording anything: records carry the name above.',
            style: TextStyle(fontSize: 13, color: AppTheme.nightMuted)),
      ])),
      const SizedBox(height: 16),
      CPlusCard(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [
        ListTile(
          leading: const Icon(Icons.lock_reset),
          title: const Text('Change password'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/account/password'),
        ),
        const Divider(indent: 16, endIndent: 16),
        // Staff cannot sign in there.
        if (!auth.isStaff) ...[
          ListTile(
            leading: const Icon(Icons.desktop_windows_outlined),
            title: const Text('Web console'),
            subtitle: Text('${Uri.parse(AppConstants.webConsoleUrl).host}\nBest on a computer'),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => _openConsole(context),
          ),
          const Divider(indent: 16, endIndent: 16),
        ],
        ListTile(
          leading: const Icon(Icons.logout, color: AppTheme.error),
          title: const Text('Sign out', style: TextStyle(color: AppTheme.error)),
          onTap: () => _signOut(context, name),
        ),
      ])),
    ]);
  }
}
