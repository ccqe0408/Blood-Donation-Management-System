import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../models/models.dart';
import '../../repositories/repositories.dart';
import 'admin_tab_bar.dart';
import 'connection_banner.dart';

class AdminShell extends StatefulWidget {
  final Widget child;
  const AdminShell({super.key, required this.child});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  static const _tabs = ['/today', '/events', '/appeals', '/account'];
  static const _titles = ['Today', 'Events', 'Appeals', 'Account'];

  late final _openAppeals = context.read<AppealRepository>().openAppealsStream();

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final index = _tabs.indexWhere(location.startsWith);
    // A title bar only on the tabs themselves; a page opened from one has its
    // own title bar with a back button, and two bars would stack.
    final onTab = _tabs.contains(location);
    return Scaffold(
      appBar: onTab ? AppBar(title: Text(_titles[index])) : null,
      body: ConnectionBanner(underStatusBar: !onTab, child: widget.child),
      // The Appeals tab carries a live count of appeals still asking donors to
      // come, so staff on site know one is running.
      // Scanning and recording take the whole screen: leaving one by a slip of
      // the thumb would lose what was typed.
      bottomNavigationBar: location.endsWith('/scan') || location.endsWith('/record') ? null : StreamBuilder<List<AppealModel>>(
        stream: _openAppeals,
        builder: (context, snapshot) => AdminTabBar(
          // Donation records, which belong to no tab, are reached from Today.
          currentIndex: index < 0 ? 0 : index,
          onTap: (i) => context.go(_tabs[i]),
          openAppeals: AppealModel.countActive(snapshot.data ?? const [], DateTime.now()),
        ),
      ),
    );
  }
}
