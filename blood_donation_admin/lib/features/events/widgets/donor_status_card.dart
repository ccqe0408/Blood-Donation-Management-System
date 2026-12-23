import 'package:flutter/material.dart';
import '../../../config/theme.dart';
import '../../../repositories/repositories.dart';

/// The answer staff look for first, readable at arm's length: green for go on,
/// red for stop, with the reason.
class AnswerCard extends StatelessWidget {
  final bool ok;
  final String title;
  final String? text;
  final IconData? icon;
  final List<Widget> children;
  const AnswerCard({super.key, required this.ok, required this.title, this.text, this.icon, this.children = const []});

  @override
  Widget build(BuildContext context) {
    final color = ok ? AppTheme.ok : AppTheme.crimson;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: ok ? AppTheme.okSoft : AppTheme.crimsonSoft,
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          border: Border.all(color: color, width: 1.5),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon ?? (ok ? Icons.check_circle_rounded : Icons.cancel_rounded), color: color, size: 44),
            const SizedBox(width: 12),
            Expanded(child: Text(
              title,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, height: 1.15, letterSpacing: -0.5, color: color),
            )),
          ]),
          if (text != null) ...[
            const SizedBox(height: 10),
            Text(text!, style: const TextStyle(fontSize: 15, height: 1.4, color: AppTheme.ink)),
          ],
          ...children,
        ]),
      ),
    );
  }
}

/// Whether the donor may give blood, why not, and what papers to see first.
class DonorStatusCard extends StatelessWidget {
  final DonorStatus status;
  const DonorStatusCard(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final ok = status.canDonate;
    return AnswerCard(
      ok: ok,
      icon: status.switchedOff ? Icons.block_rounded : null,
      title: ok ? 'Can donate' : (status.switchedOff ? 'Account switched off' : 'Cannot donate now'),
      text: status.problem,
      children: [
        for (final paper in status.papers) ...[
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.description_outlined, color: AppTheme.wait, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(paper, style: const TextStyle(color: AppTheme.ink))),
          ]),
        ],
      ],
    );
  }
}
