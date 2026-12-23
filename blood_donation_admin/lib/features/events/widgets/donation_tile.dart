import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../config/formats.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';

/// One donation in a list: who, how much, where and when. Tapping opens the
/// record, where it can be corrected or cancelled.
class DonationTile extends StatelessWidget {
  final DonationRecordModel donation;
  /// The place, left out where the whole list is about one.
  final bool showPlace;
  /// For an appeal's donations: whether the blood type still awaits the lab,
  /// and why a donation does not count.
  final bool forAppeal;
  const DonationTile({super.key, required this.donation, this.showPlace = true, this.forAppeal = false});

  @override
  Widget build(BuildContext context) {
    final d = donation;
    final cancelled = d.status == 'cancelled';
    return FutureBuilder<UserModel?>(
      future: context.read<UserRepository>().listedUser(d.userId),
      builder: (context, snap) {
        final donor = snap.data;
        final name = donor?.fullName ?? (snap.connectionState == ConnectionState.done ? 'Unknown donor' : '…');
        return ListTile(
          leading: Opacity(opacity: cancelled ? 0.45 : 1, child: BloodTypeTag(d.bloodType.isEmpty ? '?' : d.bloodType)),
          title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: cancelled ? const TextStyle(decoration: TextDecoration.lineThrough) : null),
          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text([
              '${d.volumeMl} ml',
              d.donationType == 'component' ? 'Component' : 'Whole blood',
              if (!showPlace && donor?.bloodNo != null) donor!.bloodNo!,
              if (showPlace && d.eventName.isNotEmpty) d.eventName,
            ].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(AppFormats.dateTime.format(d.donationDate), style: const TextStyle(fontSize: 13)),
            if (cancelled)
              const Padding(padding: EdgeInsets.only(top: 4), child: StatusChip(label: 'Cancelled', tone: ChipTone.crimson))
            else if (forAppeal && !d.countsTowardAppeal) ...[
              const Padding(padding: EdgeInsets.only(top: 4), child: StatusChip(label: 'Does not count', tone: ChipTone.crimson)),
              if (d.appealExclusion != null) Text(d.appealExclusion!, style: const TextStyle(fontSize: 13, color: AppTheme.crimson)),
            ] else if (forAppeal && donor != null && !donor.bloodTypeConfirmed)
              const Padding(padding: EdgeInsets.only(top: 4), child: StatusChip(label: 'Blood type: self-reported', tone: ChipTone.wait)),
          ]),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/donations/${d.id}'),
        );
      },
    );
  }
}
