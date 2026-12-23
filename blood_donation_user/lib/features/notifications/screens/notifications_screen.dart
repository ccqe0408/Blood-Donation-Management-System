import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/failure.dart';

/// The page a notice opens, or null when there is none. [all] is the donor's
/// whole list: a correction opens whatever the notice it corrects was about.
String? noticeRoute(AppNotificationModel notice, List<AppNotificationModel> all) {
  final id = notice.relatedId;
  switch (notice.type) {
    case 'blood_type_confirmed' || 'account_status':
      return '/profile';
    case 'event' || 'event_updated' || 'event_cancelled':
      return id == null ? null : '/events/$id';
    // Alerts from before appeals replaced donor requests (emergency_approved,
    // emergency_rejected) point at requests that no longer exist.
    case 'emergency' || 'emergency_fulfilled' || 'emergency_closed':
      return id == null ? null : '/emergency/$id';
    case 'donation_recorded' || 'donation_updated' || 'donation_cancelled' || 'donation_report':
      return id == null ? null : '/profile/donations/$id';
    case 'donor_deferred':
      return id == null ? null : '/profile/deferrals/$id';
    case 'correction':
      final corrected = all.where((n) => n.type != 'correction' && (n.id == notice.correctionOf || n.correctionId == notice.id)).firstOrNull;
      return corrected == null ? null : noticeRoute(corrected, all);
  }
  return null;
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final userId = (context.read<AuthBloc>().state as AuthAuthenticated).userId;
    final repo = context.read<NotificationRepository>();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.notifications), actions: [
        TextButton(onPressed: () => runAction(context, () => repo.markAllAsRead(userId)), child: Text(l10n.markAllRead)),
        const SizedBox(width: 8),
      ]),
      body: LiveData<List<AppNotificationModel>>(
        create: () => repo.userNotificationsStream(userId),
        watch: userId,
        builder: (context, notices) {
          if (notices.isEmpty) {
            return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.notifications_none, size: 64, color: AppTheme.textSecondary),
              const SizedBox(height: 16), Text(l10n.noNotifications),
            ]));
          }
          return ListView.builder(
            itemCount: notices.length,
            itemBuilder: (context, index) => _NoticeTile(
              notice: notices[index],
              all: notices,
              onRead: () => repo.markAsRead(userId, notices[index].id)
                  .catchError((Object e) => debugPrint('Notifications: could not mark as read: $e')),
            ),
          );
        },
      ),
    );
  }
}

/// One notice in full: a reason must never be cut off. A withdrawn one is
/// greyed and struck through, says why, and opens the notice that corrects it.
class _NoticeTile extends StatelessWidget {
  final AppNotificationModel notice;
  final List<AppNotificationModel> all;
  final VoidCallback onRead;
  const _NoticeTile({required this.notice, required this.all, required this.onRead});

  (IconData, Color) get _icon => switch (notice.type) {
        'emergency_approved' || 'emergency_fulfilled' => (Icons.check_circle, AppTheme.ok),
        'emergency_rejected' || 'emergency_closed' || 'donation_cancelled' => (Icons.cancel, AppTheme.error),
        'emergency' => (Icons.water_drop_rounded, AppTheme.emergency),
        'event_cancelled' => (Icons.event_busy, AppTheme.error),
        'donation_recorded' => (Icons.bloodtype, AppTheme.ok),
        'donation_updated' => (Icons.edit_note, AppTheme.wait),
        'donation_report' => (Icons.rate_review_outlined, AppTheme.info),
        'donor_deferred' => (Icons.pause_circle_outline_rounded, AppTheme.wait),
        'blood_type_confirmed' => (Icons.verified, AppTheme.ok),
        'account_status' => (Icons.manage_accounts_outlined, AppTheme.inkSecondary),
        'correction' => (Icons.published_with_changes_rounded, AppTheme.info),
        _ => (Icons.event, AppTheme.inkSecondary),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final withdrawn = notice.withdrawn;
    final correction = withdrawn ? all.where((n) => n.id == notice.correctionId || n.correctionOf == notice.id).firstOrNull : null;
    final route = withdrawn ? null : noticeRoute(notice, all);
    final opens = correction != null || route != null;
    final (icon, color) = _icon;
    final struck = withdrawn ? const TextStyle(color: AppTheme.muted, decoration: TextDecoration.lineThrough) : const TextStyle();
    final reason = (notice.withdrawReason ?? '').trim();

    return Container(
      color: notice.read ? null : AppTheme.card,
      child: ListTile(
        leading: Icon(icon, color: withdrawn ? AppTheme.muted : color),
        title: Row(children: [
          if (!notice.read)
            Container(
              width: 7, height: 7, margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(color: notice.priority == 'high' ? AppTheme.crimson : AppTheme.ink, shape: BoxShape.circle),
            ),
          Expanded(
            child: Text(notice.localizedTitle(locale),
                style: TextStyle(fontWeight: notice.read ? FontWeight.normal : FontWeight.w600).merge(struck)),
          ),
        ]),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(notice.localizedBody(locale), style: struck),
          if (withdrawn) ...[
            const SizedBox(height: 4),
            Text(l10n.noticeWithdrawn, style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.ink)),
            if (reason.isNotEmpty) Text(l10n.reasonLine(reason)),
          ],
          const SizedBox(height: 2),
          Text(DateFormat('d MMM yyyy, h:mm a', locale).format(notice.createdAt),
              style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ]),
        trailing: opens ? const Icon(Icons.chevron_right_rounded, size: 20, color: AppTheme.muted) : null,
        onTap: opens || !notice.read
            ? () {
                if (!notice.read) onRead();
                if (correction != null) {
                  _showCorrection(context, correction);
                } else if (route == '/profile') {
                  context.go(route!);
                } else if (route != null) {
                  context.push(route);
                }
              }
            : null,
      ),
    );
  }

  void _showCorrection(BuildContext context, AppNotificationModel correction) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    // Where the withdrawn notice led is also what its correction is about.
    final route = noticeRoute(notice, all);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(correction.localizedTitle(locale)),
        content: SingleChildScrollView(child: Text(correction.localizedBody(locale))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.close)),
          if (route != null)
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                context.push(route);
              },
              child: Text(l10n.openLabel),
            ),
        ],
      ),
    );
  }
}
