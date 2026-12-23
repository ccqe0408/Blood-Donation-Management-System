import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/stream_view.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';
import '../../events/widgets/donation_tile.dart';

/// What "View all" opens: every donation, or for staff those they recorded.
class DonationsScreen extends StatelessWidget {
  const DonationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    if (!auth.isStaff) return const AllDonationsScreen();
    return Scaffold(
      appBar: AppBar(title: const Text('Donations you recorded')),
      body: StreamView<List<DonationRecordModel>>(
        stream: () => context.read<DonationRepository>().recordedByStream(auth.userId),
        builder: (context, donations) => donations.isEmpty
            ? const Center(child: Text('No donations recorded yet.', style: TextStyle(color: AppTheme.muted)))
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: donations.length,
                itemBuilder: (context, i) => CPlusCard(
                  key: ValueKey(donations[i].id),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: DonationTile(donation: donations[i]),
                ),
              ),
      ),
    );
  }
}

/// Every donation, newest first, 30 at a time: more are fetched as staff
/// scroll towards the end. Pull down to see new ones.
class AllDonationsScreen extends StatefulWidget {
  const AllDonationsScreen({super.key});
  @override
  State<AllDonationsScreen> createState() => _AllDonationsScreenState();
}

class _AllDonationsScreenState extends State<AllDonationsScreen> {
  final _records = <DonationRecordModel>[];
  DocumentSnapshot? _cursor;
  bool _more = true, _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool fresh = false}) async {
    if (_loading) return;
    setState(() { _loading = true; _error = null; });
    try {
      final page = await context.read<DonationRepository>().donationsPage(after: fresh ? null : _cursor);
      if (!mounted) return;
      setState(() {
        if (fresh) _records.clear();
        _records.addAll(page.records);
        _cursor = page.cursor;
        _more = page.cursor != null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('All donations')),
      body: RefreshIndicator(
        onRefresh: () => _load(fresh: true),
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          itemCount: _records.length + 1,
          itemBuilder: (context, i) {
            if (i < _records.length) {
              return CPlusCard(
                key: ValueKey(_records[i].id),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: DonationTile(donation: _records[i]),
              );
            }
            // The last row: the next page, what went wrong, or the end.
            if (_error != null) return LoadError(error: _error!, onRetry: _load);
            if (_more) {
              if (!_loading) WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted && _more && _error == null) _load(); });
              return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
            }
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_records.isEmpty ? 'No donations recorded yet.' : 'That is all of them.',
                  textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted)),
            );
          },
        ),
      ),
    );
  }
}
