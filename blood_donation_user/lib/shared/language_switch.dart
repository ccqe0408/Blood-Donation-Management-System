import 'package:flutter/material.dart';
import '../config/app_scope.dart';
import '../config/theme.dart';

/// EN / BM for a donor who has no account yet, on the sign-in pages. A new
/// account keeps the language chosen here.
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final current = Localizations.localeOf(context).languageCode;
    Widget option(String code, String label, String name) => Semantics(
          button: true,
          selected: current == code,
          label: name,
          child: TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              foregroundColor: current == code ? AppTheme.brand : AppTheme.muted,
            ),
            onPressed: () => AppScope.maybeOf(context)?.session.setGuestLanguage(code),
            child: ExcludeSemantics(
              child: Text(label, style: TextStyle(fontWeight: current == code ? FontWeight.w700 : FontWeight.w500)),
            ),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      option('en', 'EN', 'English'),
      const SizedBox(height: 16, child: VerticalDivider(width: 1)),
      option('ms', 'BM', 'Bahasa Melayu'),
    ]);
  }
}
