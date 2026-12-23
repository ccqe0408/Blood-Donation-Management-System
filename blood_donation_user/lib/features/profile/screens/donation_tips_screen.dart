import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../config/theme.dart';
import '../../../l10n/app_localizations.dart';

class DonationTipsScreen extends StatelessWidget {
  const DonationTipsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.donationTips),
          bottom: TabBar(isScrollable: true, tabAlignment: TabAlignment.start,
            tabs: [Tab(text: l10n.beforeDonation), Tab(text: l10n.duringDonation), Tab(text: l10n.afterDonation), Tab(text: l10n.mustDo), Tab(text: l10n.dontDo)]),
        ),
        body: TabBarView(children: [
          _TipsList(tips: _beforeTips(l10n)), _TipsList(tips: _duringTips(l10n)), _TipsList(tips: _afterTips(l10n)),
          _TipsList(tips: _mustDoTips(l10n), source: l10n.tipsSource), _TipsList(tips: _dontDoTips(l10n), isDont: true, source: l10n.tipsSource),
        ]),
      ),
    );
  }
}

class _TipsList extends StatelessWidget {
  final List<_Tip> tips; final bool isDont;

  /// Where these rules come from, under the list.
  final String? source;
  const _TipsList({required this.tips, this.isDont = false, this.source});
  @override
  Widget build(BuildContext context) {
    return ListView.builder(padding: const EdgeInsets.all(16), itemCount: tips.length + (source == null ? 0 : 1), itemBuilder: (context, index) {
      if (index == tips.length) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
          child: Text(source!, style: Theme.of(context).textTheme.bodySmall),
        );
      }
      final tip = tips[index];
      return Card(margin: const EdgeInsets.only(bottom: 12), child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
        leading: Icon(tip.icon, color: isDont ? AppTheme.crimson : AppTheme.inkSecondary),
        title: Text(tip.title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(tip.description),
        trailing: tip.askFirst ? const Icon(Icons.chevron_right_rounded, color: AppTheme.muted) : null,
        onTap: tip.askFirst ? () => context.push('/profile/help') : null,
      ));
    });
  }
}

class _Tip {
  final IconData icon;
  final String title;
  final String description;

  /// Only the blood bank can say: a tap opens Help & Contact.
  final bool askFirst;
  const _Tip({required this.icon, required this.title, required this.description, this.askFirst = false});
}

List<_Tip> _beforeTips(AppLocalizations l) => [
  _Tip(icon: Icons.water_drop, title: l.tipHydrateTitle, description: l.tipHydrateDesc),
  _Tip(icon: Icons.restaurant, title: l.tipEatTitle, description: l.tipEatDesc),
  _Tip(icon: Icons.bed, title: l.tipSleepTitle, description: l.tipSleepDesc),
  _Tip(icon: Icons.fitness_center, title: l.tipExerciseTitle, description: l.tipExerciseDesc),
  _Tip(icon: Icons.badge, title: l.tipIdTitle, description: l.tipIdDesc),
];
List<_Tip> _duringTips(AppLocalizations l) => [
  _Tip(icon: Icons.self_improvement, title: l.tipRelaxTitle, description: l.tipRelaxDesc),
  _Tip(icon: Icons.front_hand, title: l.tipBallTitle, description: l.tipBallDesc),
  _Tip(icon: Icons.report_problem, title: l.tipSpeakTitle, description: l.tipSpeakDesc),
];
List<_Tip> _afterTips(AppLocalizations l) => [
  _Tip(icon: Icons.timer, title: l.tipRestTitle, description: l.tipRestDesc),
  _Tip(icon: Icons.water_drop, title: l.tipFluidsTitle, description: l.tipFluidsDesc),
  _Tip(icon: Icons.healing, title: l.tipBandageTitle, description: l.tipBandageDesc),
  _Tip(icon: Icons.no_drinks, title: l.tipAlcoholTitle, description: l.tipAlcoholDesc),
];
List<_Tip> _mustDoTips(AppLocalizations l) => [
  _Tip(icon: Icons.check_circle, title: l.tipHealthyTitle, description: l.tipHealthyDesc),
  _Tip(icon: Icons.cake, title: l.tipAgeTitle, description: l.tipAgeDesc),
  _Tip(icon: Icons.monitor_weight, title: l.tipWeightTitle, description: l.tipWeightDesc),
  _Tip(icon: Icons.calendar_today, title: l.tipWaitTitle, description: l.tipWaitDesc),
];
List<_Tip> _dontDoTips(AppLocalizations l) => [
  _Tip(icon: Icons.sick, title: l.tipSickTitle, description: l.tipSickDesc),
  _Tip(icon: Icons.medication, title: l.tipMedsTitle, description: l.tipMedsDesc),
  _Tip(icon: Icons.pregnant_woman, title: l.tipPregnancyTitle, description: l.tipPregnancyDesc),
  _Tip(icon: Icons.local_hospital, title: l.tipSurgeryTitle, description: l.tipSurgeryDesc),
  _Tip(icon: Icons.push_pin_outlined, title: l.tipAcupunctureTitle, description: l.tipAcupunctureDesc),
  _Tip(icon: Icons.support_agent, title: l.tipAskFirstTitle, description: l.tipAskFirstDesc, askFirst: true),
];
