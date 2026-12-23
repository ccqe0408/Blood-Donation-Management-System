import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import 'on_site_view.dart';

/// The event as it runs: booked, arrived, donated and deferred, each opening
/// its names; and below, the donors checked in and waiting, first come first.
/// Tapping one records their donation without scanning them again.
class OnSiteCard extends StatelessWidget {
  final EventModel event;
  const OnSiteCard({super.key, required this.event});

  @override
  Widget build(BuildContext context) => OnSiteView(eventId: event.id, builder: (context, data) {
        final s = data.summary;
        final ended = event.derivedStatus == 'completed';
        final since = {for (final c in data.checkIns) c.userId: c.checkedInAt};
        void open(String list) => context.push('/events/${event.id}/donors/$list');
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionHeader(ended ? 'How the event went' : 'On site'),
          CPlusCard(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            child: Column(children: [
              Row(children: [
                _Count('Booked', s.booked, AppTheme.inkSecondary, () => open('booked')),
                _Count('Arrived', s.arrived, AppTheme.info, () => open('arrived')),
                _Count('Donated', s.donated, AppTheme.ok, () => open('donated')),
                _Count('Deferred', s.deferred, AppTheme.crimson, () => open('deferred')),
              ]),
              if (s.notArrived > 0) ...[
                const Divider(indent: 12, endIndent: 12),
                ListTile(
                  dense: true,
                  title: Text('${ended ? 'Did not come' : 'Not here yet'} (${s.notArrived})'),
                  subtitle: Text(ended ? 'Booked donors who did not arrive' : 'Booked donors you can call'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => open('missing'),
                ),
              ],
            ]),
          ),
          if (!ended || s.waitingUserIds.isNotEmpty) ...[
            const SizedBox(height: 20),
            SectionHeader('Waiting (${s.waitingUserIds.length})'),
            CPlusCard(
              padding: s.waitingUserIds.isEmpty ? const EdgeInsets.all(18) : const EdgeInsets.symmetric(vertical: 4),
              child: s.waitingUserIds.isEmpty
                  ? const Text('No one is waiting. Donors appear here once checked in.', style: TextStyle(color: AppTheme.muted))
                  : Column(children: [
                      for (final (i, id) in s.waitingUserIds.indexed) ...[
                        if (i > 0) const Divider(indent: 18, endIndent: 18),
                        _WaitingTile(
                          key: ValueKey(id), userId: id, since: since[id]!,
                          onTap: () => context.push('/events/${event.id}/record', extra: id),
                        ),
                      ],
                    ]),
            ),
          ],
        ]);
      });
}

class _Count extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  final VoidCallback onTap;
  const _Count(this.label, this.value, this.color, this.onTap);

  @override
  Widget build(BuildContext context) => Expanded(child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusInput),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(children: [
            Text('$value', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: color)),
            Text(label, style: const TextStyle(fontSize: 13, color: AppTheme.muted)),
          ]),
        ),
      ));
}

class _WaitingTile extends StatelessWidget {
  final String userId;
  final DateTime since;
  final VoidCallback onTap;
  const _WaitingTile({super.key, required this.userId, required this.since, required this.onTap});

  @override
  Widget build(BuildContext context) => FutureBuilder<UserModel?>(
        future: context.read<UserRepository>().listedUser(userId),
        builder: (context, snap) {
          final user = snap.data;
          return ListTile(
            leading: BloodTypeTag(user == null || user.bloodType.isEmpty ? '?' : user.bloodType),
            title: Text(user?.fullName ?? '…'),
            subtitle: Text(user?.bloodNo ?? 'No Blood No'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [WaitedSince(since), const Icon(Icons.chevron_right)]),
            onTap: onTap,
          );
        },
      );
}
