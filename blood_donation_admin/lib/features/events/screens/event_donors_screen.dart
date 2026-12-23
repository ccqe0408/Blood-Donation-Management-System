import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../config/errors.dart';
import '../../../config/formats.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/offline.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';
import '../widgets/on_site_view.dart';

/// The names behind one of an event's numbers: 'booked', 'missing' (booked,
/// not here yet), 'arrived', 'donated' or 'deferred'.
class EventDonorsScreen extends StatelessWidget {
  final String eventId;
  final String list;
  const EventDonorsScreen({super.key, required this.eventId, required this.list});

  static const _titles = {'booked': 'Booked', 'missing': 'Not here yet', 'arrived': 'Arrived', 'donated': 'Donated', 'deferred': 'Deferred'};

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_titles[list] ?? 'Donors')),
      body: OnSiteView(eventId: eventId, builder: (context, data) {
        final s = data.summary;
        final ids = switch (list) {
          'booked' => s.bookedUserIds,
          'missing' => s.notArrivedUserIds,
          'arrived' => s.arrivedUserIds,
          'donated' => s.donatedUserIds,
          _ => s.deferredUserIds,
        }.toList();
        if (ids.isEmpty) return const Center(child: Text('No one on this list.', style: TextStyle(color: AppTheme.muted)));
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: ids.length + 1,
          itemBuilder: (context, i) => i < ids.length
              ? CPlusCard(
                  key: ValueKey(ids[i]),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: _row(context, ids[i], data),
                )
              : list == 'deferred'
                  ? const Text('Only whoever recorded a deferral, or a super admin, can cancel it.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: AppTheme.muted))
                  : const SizedBox.shrink(),
        );
      }),
    );
  }

  Widget _row(BuildContext context, String id, OnSite data) {
    final auth = context.watch<AuthBloc>().state as AuthAuthenticated;
    final offline = OfflineScope.of(context);
    final checkIn = data.checkIns.where((c) => c.userId == id).firstOrNull;
    final donation = data.donations.where((d) => d.userId == id).firstOrNull;
    final deferral = data.deferrals.where((d) => d.userId == id).firstOrNull;
    final note = switch (list) {
      'booked' => data.summary.arrivedUserIds.contains(id) ? 'Arrived' : 'Not here yet',
      'arrived' => [
          if (checkIn != null) AppFormats.time.format(checkIn.checkedInAt),
          data.summary.bookedUserIds.contains(id) ? 'Booked' : 'Walk-in',
          if (donation != null) 'Donated' else if (deferral != null) 'Deferred' else 'Waiting',
        ].join(' · '),
      'donated' => '${donation!.volumeMl} ml · ${AppFormats.time.format(donation.donationDate)}',
      'deferred' => '${deferral!.reasonLabel} · ${deferral.permanent ? 'for good' : 'until ${AppFormats.date.format(deferral.deferredUntil!)}'}',
      _ => null,
    };
    // Staff open only the records they entered.
    final mayOpen = list == 'donated' && (!auth.isStaff || auth.canChange(donation!.recordedBy));

    Widget? action(UserModel? user) {
      final name = user?.fullName ?? 'This donor';
      final mobile = user?.mobile ?? '';
      return switch (list) {
        'booked' || 'missing' when mobile.isNotEmpty => IconButton(
            icon: const Icon(Icons.phone_outlined), tooltip: 'Call $mobile', onPressed: () => launchUrl(Uri.parse('tel:$mobile'))),
        'arrived' when checkIn != null && donation == null && deferral == null => IconButton(
            icon: const Icon(Icons.undo), tooltip: 'Undo check-in', onPressed: offline ? null : () => _undoCheckIn(context, checkIn, name)),
        'deferred' when auth.canChange(deferral!.recordedBy) => IconButton(
            icon: const Icon(Icons.undo), tooltip: 'Cancel deferral',
            onPressed: offline ? null : () => _cancelDeferral(context, deferral, name, auth.userId)),
        _ => mayOpen ? const Icon(Icons.chevron_right) : null,
      };
    }

    return FutureBuilder<UserModel?>(
      future: context.read<UserRepository>().listedUser(id),
      builder: (context, snap) {
        final user = snap.data;
        return ListTile(
          leading: BloodTypeTag(user == null || user.bloodType.isEmpty ? '?' : user.bloodType),
          title: Text(user?.fullName ?? (snap.connectionState == ConnectionState.done ? 'Unknown donor' : '…'),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text([
            [user?.bloodNo ?? 'No Blood No', if (user != null && user.icPassport.isNotEmpty) DonorIdentity.mask(user.icPassport)].join(' · '),
            if (note != null) note,
          ].join('\n')),
          trailing: action(user),
          onTap: mayOpen ? () => context.push('/donations/${donation!.id}') : null,
        );
      },
    );
  }

  /// Asks first, then does [act] and says how it went.
  Future<void> _ask(
    BuildContext context, {
    required String title, required String text, required String yes,
    required Future<void> Function() act, required String done, required String failed,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
      ],
    ));
    if (ok != true) return;
    try {
      await act();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$failed ${friendlyError(e)}'), backgroundColor: AppTheme.error));
    }
  }

  Future<void> _undoCheckIn(BuildContext context, CheckInModel checkIn, String name) {
    final onSite = context.read<OnSiteRepository>();
    return _ask(context,
        title: 'Undo check-in?', text: '$name will be removed from the list of donors who arrived.', yes: 'Undo check-in',
        act: () => onSite.undoCheckIn(eventId, checkIn.userId),
        done: 'Check-in of $name undone', failed: '$name is still checked in.');
  }

  Future<void> _cancelDeferral(BuildContext context, DeferralModel deferral, String name, String adminId) {
    final onSite = context.read<OnSiteRepository>();
    return _ask(context,
        title: 'Cancel this deferral?', yes: 'Cancel deferral',
        text: 'Only if it was entered by mistake. $name will be able to donate again straight away.',
        act: () => onSite.cancelDeferral(deferral, adminId),
        done: 'Deferral of $name cancelled', failed: '$name is still deferred.');
  }
}
