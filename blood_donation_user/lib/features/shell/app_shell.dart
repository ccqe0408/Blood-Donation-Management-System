import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../models/models.dart';
import '../../repositories/repositories.dart';
import '../../features/auth/bloc/auth_bloc.dart';
import '../../features/auth/bloc/auth_state.dart';
import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/cplus.dart';
import '../../shared/donor_standing_scope.dart';

class AppShell extends StatelessWidget {
  final Widget child;
  const AppShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    return DonorStandingHost(
      userId: auth.userId,
      child: Builder(builder: (context) => _shell(context, DonorStandingScope.of(context))),
    );
  }

  Widget _shell(BuildContext context, DonorStanding? standing) {
    final l10n = AppLocalizations.of(context)!;
    final deactivated = standing?.deactivated ?? false;
    final location = GoRouterState.of(context).uri.path;

    int currentIndex = 0;
    if (location.startsWith('/events')) currentIndex = 1;
    if (location.startsWith('/emergency')) currentIndex = 2;
    if (location.startsWith('/profile')) currentIndex = 3;
    final titles = [l10n.home, l10n.events, l10n.emergency, l10n.profile];
    const tabPaths = ['/home', '/events', '/emergency', '/profile'];

    return Scaffold(
      // A title bar only on the tab pages: Home draws its own greeting row
      // with the bell, and a page opened from a tab has its own bar with a
      // back button (two bars would stack).
      appBar: currentIndex == 0 || location != tabPaths[currentIndex]
          ? null
          : AppBar(
              title: Text(titles[currentIndex]),
              actions: const [NotificationBell(), SizedBox(width: 14)],
            ),
      body: Column(children: [
        if (deactivated) _DeactivatedBanner(reason: standing!.user.deactivationReason),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            // The banner already clears the status bar.
            removeTop: deactivated,
            child: location == '/home' ? SafeArea(bottom: false, child: child) : child,
          ),
        ),
      ]),
      bottomNavigationBar: FloatingTabBar(
        currentIndex: currentIndex,
        onTap: (index) {
          switch (index) {
            case 0: context.go('/home');
            case 1: context.go('/events');
            case 2: context.go('/emergency');
            case 3: context.go('/profile');
          }
        },
        items: [
          FloatingTabItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: l10n.home),
          FloatingTabItem(icon: Icons.calendar_month_outlined, activeIcon: Icons.calendar_month_rounded, label: l10n.events),
          FloatingTabItem(icon: Icons.water_drop_outlined, activeIcon: Icons.water_drop_rounded, label: l10n.emergency),
          FloatingTabItem(icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: l10n.profile),
        ],
      ),
    );
  }
}

/// Stays at the top of every page while the blood bank has the donor's account
/// switched off: what that means, why, and whom to ask.
class _DeactivatedBanner extends StatelessWidget {
  final String reason;
  const _DeactivatedBanner({required this.reason});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Material(
      color: AppTheme.crimsonSoft,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 8, 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.block_rounded, size: 18, color: AppTheme.crimson)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l10n.deactivatedTitle, style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.crimson)),
                if (reason.trim().isNotEmpty) Text(l10n.reasonLine(reason.trim()), style: Theme.of(context).textTheme.bodyMedium),
                Text(l10n.deactivatedBody, style: Theme.of(context).textTheme.bodySmall),
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 40), foregroundColor: AppTheme.crimson),
                  onPressed: () => context.push('/profile/help'),
                  child: Text(l10n.contactBloodBank),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The round bell with a crimson count badge when there are unread notifications.
/// One subscription per bell, kept across rebuilds: a new stream on each
/// rebuild would reset the dot and read the notifications again.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});
  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  String? _userId;
  Stream<int>? _unread;

  Stream<int> _unreadFor(String userId) {
    if (_userId != userId) {
      _userId = userId;
      _unread = context.read<NotificationRepository>().unreadCountStream(userId);
    }
    return _unread!;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    return StreamBuilder<int>(
      stream: _unreadFor(auth.userId),
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;
        return RoundIconButton(
          icon: Icons.notifications_none_rounded,
          tooltip: count > 0 ? '${l10n.notifications} ($count)' : l10n.notifications,
          badge: count > 0 ? Badge(label: Text(count > 99 ? '99+' : '$count')) : null,
          onPressed: () => context.push('/notifications'),
        );
      },
    );
  }
}
