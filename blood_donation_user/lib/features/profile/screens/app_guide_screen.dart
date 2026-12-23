import 'package:flutter/material.dart';
import '../../../config/theme.dart';
import '../../../l10n/app_localizations.dart';

class AppGuideScreen extends StatelessWidget {
  const AppGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appGuide)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _GuideSection(
            icon: Icons.person_add,
            title: l10n.guideRegisterTitle,
            steps: [
              l10n.guideRegisterStep1,
              l10n.guideRegisterStep2,
              l10n.guideRegisterStep3,
              l10n.guideRegisterStep4,
            ],
          ),
          _GuideSection(
            icon: Icons.event_available,
            title: l10n.guideBookTitle,
            steps: [
              l10n.guideBookStep1,
              l10n.guideBookStep2,
              l10n.guideBookStep3,
              l10n.guideBookStep4,
            ],
          ),
          _GuideSection(
            icon: Icons.emergency,
            title: l10n.guideEmergencyTitle,
            steps: [
              l10n.guideEmergencyStep1,
              l10n.guideEmergencyStep2,
              l10n.guideEmergencyStep3,
              l10n.guideEmergencyStep4,
            ],
          ),
          _GuideSection(
            icon: Icons.qr_code,
            title: l10n.guideQrTitle,
            steps: [
              l10n.guideQrStep1,
              l10n.guideQrStep2,
              l10n.guideQrStep3,
            ],
          ),
          _GuideSection(
            icon: Icons.notifications_active,
            title: l10n.guideNotifTitle,
            steps: [
              l10n.guideNotifStep1,
              l10n.guideNotifStep2,
              l10n.guideNotifStep3,
            ],
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _GuideSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<String> steps;

  const _GuideSection({required this.icon, required this.title, required this.steps});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, color: AppTheme.inkSecondary),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            ]),
            const SizedBox(height: 12),
            ...List.generate(steps.length, (i) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 24, height: 24,
                    decoration: const BoxDecoration(color: AppTheme.sunken, shape: BoxShape.circle),
                    child: Center(child: Text('${i + 1}', style: const TextStyle(color: AppTheme.ink, fontSize: 12, fontWeight: FontWeight.w600))),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(steps[i], style: const TextStyle(fontSize: 14, height: 1.4))),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }
}
