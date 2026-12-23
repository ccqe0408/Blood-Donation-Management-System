import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/stream_view.dart';
import '../../events/widgets/donation_tile.dart';

/// The latest donations recorded, or only those by [onlyBy].
class RecentDonationsSection extends StatelessWidget {
  final String? onlyBy;
  const RecentDonationsSection({super.key, this.onlyBy});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(onlyBy == null ? 'Recent donations' : 'Donations you recorded', action: 'View all', onAction: () => context.push('/today/donations')),
      CPlusCard(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: StreamView<List<DonationRecordModel>>(
          stream: () {
            final donations = context.read<DonationRepository>();
            return onlyBy == null ? donations.recentDonationsStream() : donations.recordedByStream(onlyBy!).map((all) => all.take(5).toList());
          },
          builder: (context, donations) => donations.isEmpty
              ? const Padding(padding: EdgeInsets.all(18), child: Text('No donations recorded yet.', style: TextStyle(color: AppTheme.muted)))
              : Column(children: [
                  for (final (i, d) in donations.indexed) ...[
                    if (i > 0) const Divider(indent: 18, endIndent: 18),
                    DonationTile(key: ValueKey(d.id), donation: d),
                  ],
                ]),
        ),
      ),
    ]);
  }
}
