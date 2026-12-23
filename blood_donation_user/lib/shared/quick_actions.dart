import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/theme.dart';

/// Opens [uri] in its own app (Waze, Google Maps, WhatsApp, Calendar), or
/// shows [failText] when nothing can open it.
Future<void> openExternal(BuildContext context, Uri uri, String failText) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (e) {
    debugPrint('Could not open $uri: $e');
  }
  if (!opened) messenger.showSnackBar(SnackBar(content: Text(failText), backgroundColor: AppTheme.error));
}

class QuickAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const QuickAction({required this.icon, required this.label, required this.onTap});
}

/// A row of round icon buttons with a label under each, the way a maps app
/// lays out a place's actions: four choices in one glance instead of four
/// full-width buttons.
class QuickActionRow extends StatelessWidget {
  final List<QuickAction> actions;
  const QuickActionRow({super.key, required this.actions});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (final a in actions)
        Expanded(
          child: Semantics(
            button: true,
            label: a.label,
            child: InkWell(
              onTap: a.onTap,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppTheme.card,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.hairlineStrong),
                    ),
                    child: Icon(a.icon, size: 22, color: AppTheme.brand),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    a.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.inkSecondary),
                  ),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}
