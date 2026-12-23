import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/stream_view.dart';
import '../widgets/donation_tile.dart';

/// Every donation recorded at one event, with a search by donor.
class EventDonationHistoryScreen extends StatefulWidget {
  final String eventId;
  const EventDonationHistoryScreen({super.key, required this.eventId});
  @override
  State<EventDonationHistoryScreen> createState() => _EventDonationHistoryScreenState();
}

class _EventDonationHistoryScreenState extends State<EventDonationHistoryScreen> {
  final _search = TextEditingController();
  String _type = 'all';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// The donors of [donations] whose name or Blood No contains the search.
  Future<Set<String>> _matching(List<DonationRecordModel> donations) async {
    final users = context.read<UserRepository>();
    final query = _search.text.trim().toLowerCase();
    final found = <String>{};
    for (final id in donations.map((d) => d.userId).toSet()) {
      final user = await users.listedUser(id);
      if (user == null) continue;
      if (user.fullName.toLowerCase().contains(query) || (user.bloodNo ?? '').toLowerCase().contains(query)) found.add(id);
    }
    return found;
  }

  Widget _list(List<DonationRecordModel> donations) => donations.isEmpty
      ? const Center(child: Text('No donations found.', style: TextStyle(color: AppTheme.muted)))
      : ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: donations.length,
          itemBuilder: (context, i) => CPlusCard(
            key: ValueKey(donations[i].id),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: DonationTile(donation: donations[i], showPlace: false),
          ),
        );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Donation history')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            controller: _search,
            decoration: InputDecoration(
              hintText: 'Search by name or Blood No',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(icon: const Icon(Icons.clear), tooltip: 'Clear', onPressed: () => setState(_search.clear)),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(spacing: 8, children: [
              for (final (value, label) in const [('all', 'All'), ('whole_blood', 'Whole blood'), ('component', 'Component')])
                ChoiceChip(
                  label: Text(label, style: TextStyle(color: _type == value ? Colors.white : AppTheme.inkSecondary)),
                  selected: _type == value,
                  onSelected: (_) => setState(() => _type = value),
                ),
            ]),
          ),
        ),
        Expanded(
          child: StreamView<List<DonationRecordModel>>(
            stream: () => context.read<DonationRepository>().eventDonationsStream(widget.eventId),
            builder: (context, all) {
              final donations = all.where((d) => _type == 'all' || d.donationType == _type).toList();
              if (_search.text.trim().isEmpty) return _list(donations);
              return FutureBuilder<Set<String>>(
                future: _matching(donations),
                builder: (context, snap) {
                  if (snap.hasError) return LoadError(error: snap.error!, onRetry: () => setState(() {}));
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  return _list(donations.where((d) => snap.data!.contains(d.userId)).toList());
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}
