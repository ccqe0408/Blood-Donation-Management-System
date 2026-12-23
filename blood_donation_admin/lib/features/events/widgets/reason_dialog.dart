import 'package:flutter/material.dart';
import '../../../config/theme.dart';

/// Asks staff why before a change that stays on the record: cancelling or
/// editing a donation, or recording a donor the eligibility check warned
/// about. Returns the reason, or null if they back out. [suggestions] fill
/// the box with a common reason in one tap.
Future<String?> showReasonDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  List<String> suggestions = const [],
  bool destructive = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ReasonDialog(
      title: title, message: message, confirmLabel: confirmLabel, suggestions: suggestions, destructive: destructive,
    ),
  );
}

class _ReasonDialog extends StatefulWidget {
  final String title, message, confirmLabel;
  final List<String> suggestions;
  final bool destructive;
  const _ReasonDialog({
    required this.title, required this.message, required this.confirmLabel, required this.suggestions, required this.destructive,
  });

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _reason = TextEditingController();

  @override
  void initState() {
    super.initState();
    _reason.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reason = _reason.text.trim();
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.message),
        const SizedBox(height: 12),
        if (widget.suggestions.isNotEmpty) ...[
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final s in widget.suggestions) ActionChip(label: Text(s), onPressed: () => _reason.text = s),
          ]),
          const SizedBox(height: 8),
        ],
        TextField(
          controller: _reason,
          autofocus: widget.suggestions.isEmpty,
          maxLines: 2,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Reason', helperText: 'Kept in the record history.'),
        ),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Back')),
        ElevatedButton(
          style: widget.destructive ? ElevatedButton.styleFrom(backgroundColor: AppTheme.error) : null,
          onPressed: reason.isEmpty ? null : () => Navigator.pop(context, reason),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
