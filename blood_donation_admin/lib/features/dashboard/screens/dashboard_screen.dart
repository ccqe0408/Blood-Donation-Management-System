import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';
import '../widgets/kpi_row.dart';
import '../widgets/alerts_section.dart';
import '../widgets/recent_donations_section.dart';
import '../widgets/today_events_section.dart';

/// The Today tab: what staff on site need first - today's events with the
/// scanner, then what needs attention - and the figures below. Staff work on
/// site only: they see appeals and their own records, not the figures.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const TodayEventsSection(),
        const SizedBox(height: 6),
        if (auth.isStaff) const OpenAppealsSection() else const AlertsSection(),
        const SizedBox(height: 18),
        if (!auth.isStaff) ...const [KpiRow(), SizedBox(height: 18)],
        RecentDonationsSection(onlyBy: auth.isStaff ? auth.userId : null),
      ]),
    );
  }
}
