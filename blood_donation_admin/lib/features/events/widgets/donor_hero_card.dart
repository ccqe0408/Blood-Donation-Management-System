import 'package:flutter/material.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../shared/cplus.dart';
import 'masked_id.dart';

/// The donor being recorded: the record screen's one dark card (DESIGN.md,
/// admin app), with who they are, their blood type and what staff must check.
class DonorHeroCard extends StatelessWidget {
  final UserModel donor;
  const DonorHeroCard({super.key, required this.donor});

  @override
  Widget build(BuildContext context) {
    final weight = donor.weightKg;
    return HeroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          InitialsAvatar(name: donor.fullName, size: 52, onNight: true),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(donor.fullName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500, letterSpacing: -0.2, color: Colors.white)),
              const SizedBox(height: 2),
              Text(donor.bloodNo ?? 'No Blood No yet',
                  style: const TextStyle(fontSize: 13, color: AppTheme.nightMuted, fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ),
          const SizedBox(width: 8),
          BloodTypeTag(donor.bloodType.isEmpty ? '?' : donor.bloodType, onNight: true, height: 34),
        ]),
        const SizedBox(height: 6),
        // The masked IC with its show / hide toggle, in the card's muted text.
        DefaultTextStyle.merge(
          style: const TextStyle(fontSize: 13, color: AppTheme.nightMuted),
          child: IconTheme.merge(
            data: const IconThemeData(color: AppTheme.nightMuted),
            child: Padding(padding: const EdgeInsets.only(left: 66), child: MaskedId(donor, key: ValueKey(donor.id))),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          donor.bloodTypeConfirmed
              ? const StatusChip(label: 'Lab confirmed', tone: ChipTone.info, onNight: true)
              : const StatusChip(label: 'Self-reported type', tone: ChipTone.wait, onNight: true),
          if (weight != null) StatusChip(label: '$weight kg in profile', tone: ChipTone.muted, onNight: true),
        ]),
        const SizedBox(height: 16),
        const HeroDivider(),
        const SizedBox(height: 12),
        const Text("Check the name and number against the donor's identity card.",
            style: TextStyle(fontSize: 13, color: AppTheme.nightMuted)),
      ]),
    );
  }
}
