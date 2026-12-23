import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../config/app_scope.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';

/// After a donor's first booking or pledge, says what reminders are for and
/// then asks the phone for permission - once per account, and never at launch.
Future<void> offerReminders(BuildContext context, UserModel user) async {
  final reminders = AppScope.maybeOf(context)?.reminders;
  if (reminders == null || user.reminderPermissionAsked || !user.remindersEnabled) return;
  final users = context.read<UserRepository>();
  try {
    if (await reminders.allowed() || !context.mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.alarm_rounded, size: 36),
        title: Text(l10n.remindersAskTitle),
        content: Text(l10n.remindersAskBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.notNow)),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.remindersAskYes)),
        ],
      ),
    );
    users.updateUser(user.id, {'reminderPermissionAsked': true}).catchError(
      (Object e) => debugPrint('Reminders: could not save that the donor was asked: $e'),
    );
    if (yes == true) await reminders.request();
  } catch (e) {
    // The booking itself went through; only the offer is lost.
    debugPrint('Reminders: could not ask for permission: $e');
  }
}
