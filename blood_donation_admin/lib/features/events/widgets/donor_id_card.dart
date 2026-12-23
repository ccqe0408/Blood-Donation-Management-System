import 'package:flutter/material.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../shared/cplus.dart';
import 'masked_id.dart';

/// Who was just scanned, to be checked against their identity card.
class DonorIdCard extends StatelessWidget {
  final UserModel donor;
  final List<Widget> chips;
  const DonorIdCard(this.donor, {super.key, this.chips = const []});

  @override
  Widget build(BuildContext context) => CPlusCard(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(donor.fullName, style: Theme.of(context).textTheme.titleLarge)),
            const SizedBox(width: 8),
            BloodTypeTag(donor.bloodType.isEmpty ? '?' : donor.bloodType),
          ]),
          const SizedBox(height: 4),
          Text('Blood No: ${donor.bloodNo ?? 'N/A'}'),
          MaskedId(donor, key: ValueKey(donor.id)),
          const Text("Check the name and number against the donor's identity card.", style: TextStyle(fontSize: 13, color: AppTheme.muted)),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            StatusChip(
              label: donor.bloodTypeConfirmed ? 'Lab confirmed' : (donor.bloodType.isEmpty ? 'Blood type not known' : 'Self-reported type'),
              tone: donor.bloodTypeConfirmed ? ChipTone.info : ChipTone.wait,
            ),
            ...chips,
          ]),
        ]),
      );
}
