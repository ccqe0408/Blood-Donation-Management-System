import 'package:flutter/material.dart';
import '../../../shared/cplus.dart';
import '../../../shared/offline.dart';
import '../../../shared/stream_view.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../config/formats.dart';
import '../../../config/errors.dart';
import '../../../config/theme.dart';
import '../../../config/constants.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';
import '../widgets/reason_dialog.dart';
import '../widgets/scanner_page.dart';

class EditDonationScreen extends StatelessWidget {
  final String donationId;
  const EditDonationScreen({super.key, required this.donationId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit donation')),
      body: StreamView<DonationRecordModel?>(
        stream: () => context.read<DonationRepository>().donationStream(donationId),
        builder: (context, donation) {
          if (donation == null) return const Center(child: Text('This record no longer exists.'));
          if (donation.status == 'cancelled') {
            return const Center(child: Text('This record has been cancelled and can no longer be edited.'));
          }
          return StreamView<UserModel?>(
            stream: () => Stream.fromFuture(context.read<UserRepository>().getUserById(donation.userId)),
            builder: (context, donor) => StreamView<List<EventModel>>(
              // Given for an appeal, a donation belongs to no event.
              stream: () => donation.eventId.isEmpty
                  ? Stream.value(const [])
                  : Stream.fromFuture(context.read<EventRepository>().eventsOn(donation.donationDate)),
              builder: (context, events) =>
                  _EditForm(donation: donation, typeConfirmed: donor?.bloodTypeConfirmed ?? false, sameDay: events),
            ),
          );
        },
      ),
    );
  }
}

class _EditForm extends StatefulWidget {
  final DonationRecordModel donation;
  /// The lab has confirmed the donor's type: only the web console changes it.
  final bool typeConfirmed;
  /// The events held on the day of the donation, which it can be moved to.
  final List<EventModel> sameDay;
  const _EditForm({required this.donation, required this.typeConfirmed, required this.sameDay});
  @override
  State<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends State<_EditForm> {
  late String _bloodType;
  late String _donationType;
  late int? _volumeMl;
  late final _bagController = TextEditingController(text: widget.donation.bagNo ?? '');
  late TextEditingController _notesController;
  late String _eventId = widget.donation.eventId;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _bloodType = widget.donation.bloodType;
    _donationType = widget.donation.donationType;
    _volumeMl = widget.donation.volumeMl;
    _notesController = TextEditingController(text: widget.donation.notes ?? '');
  }

  @override
  void dispose() {
    _notesController.dispose();
    _bagController.dispose();
    super.dispose();
  }

  DateTime get _nextEligibleDate =>
      DonationRecordModel.calculateNextEligible(widget.donation.donationDate, _donationType);

  /// Saves the corrections once staff say why; the change and the reason go
  /// into the record's history.
  Future<void> _save() async {
    if (_volumeMl == null) return;
    final typed = _bagController.text.trim();
    final bagNo = normaliseBagNo(typed);
    // Records from before bags were scanned may stay without one.
    if (bagNo == null && (typed.isNotEmpty || widget.donation.bagNo != null)) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The bag number has 4 to 30 letters and digits.'), backgroundColor: AppTheme.error));
      return;
    }
    final event = _eventId == widget.donation.eventId ? null : widget.sameDay.firstWhere((e) => e.id == _eventId);
    final updated = widget.donation.copyWith(
      eventId: event?.id, eventName: event?.name, location: event?.locationName,
      bloodType: _bloodType,
      donationType: _donationType,
      volumeMl: _volumeMl,
      nextEligibleDate: _nextEligibleDate,
      notes: _notesController.text.trim(),
      bagNo: bagNo,
    );
    final changes = RecordChange.diff(widget.donation, updated);
    if (changes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nothing has been changed.')));
      return;
    }
    final summary = RecordChange(id: '', action: 'edited', by: '', at: DateTime.now(), changes: changes).changeSummary;
    final reason = await showReasonDialog(
      context,
      title: 'Save changes?',
      message: summary,
      confirmLabel: 'Save',
      suggestions: const ['Typing mistake', 'Wrong bag volume entered', 'Wrong bag number', 'Recorded under the wrong event'],
    );
    if (reason == null || !mounted) return;
    final adminId = (context.read<AuthBloc>().state as AuthAuthenticated).userId;
    setState(() => _isSubmitting = true);
    try {
      await context.read<DonationRepository>().updateDonationRecord(widget.donation, updated, reason: reason, adminId: adminId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Donation record updated')));
        context.pop();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Not saved. ${friendlyError(e)}'), backgroundColor: AppTheme.error));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = AppFormats.date;
    final offline = OfflineScope.of(context);
    return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.donation.eventId.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                initialValue: _eventId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Event', helperText: 'Only another event on the same day. The check-in moves with it.', helperMaxLines: 2),
                items: [
                  if (!widget.sameDay.any((e) => e.id == widget.donation.eventId))
                    DropdownMenuItem(value: widget.donation.eventId, child: Text(widget.donation.eventName, overflow: TextOverflow.ellipsis)),
                  for (final e in widget.sameDay)
                    DropdownMenuItem(value: e.id, child: Text('${e.name} · ${e.locationName}', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _eventId = v ?? _eventId),
              ),
              const SizedBox(height: 12),
            ],
            if (widget.typeConfirmed)
              InputDecorator(
                decoration: const InputDecoration(labelText: 'Blood type', helperText: 'Lab confirmed. Only the web console can change it.'),
                child: Text(_bloodType.isEmpty ? 'Not known' : _bloodType),
              )
            else DropdownButtonFormField<String>(
              initialValue: _bloodType,
              decoration: const InputDecoration(labelText: 'Blood type', helperText: 'Self-reported until the lab confirms it'),
              items: [
                if (widget.donation.bloodType.isEmpty) const DropdownMenuItem(value: '', child: Text('Not known')),
                for (final t in AppConstants.bloodTypes) DropdownMenuItem(value: t, child: Text(t)),
              ],
              onChanged: (v) => setState(() => _bloodType = v ?? _bloodType),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _donationType,
              decoration: const InputDecoration(labelText: 'Donation type', prefixIcon: Icon(Icons.medical_services_outlined)),
              items: const [
                DropdownMenuItem(value: 'whole_blood', child: Text('Whole blood')),
                DropdownMenuItem(value: 'component', child: Text('Component')),
              ],
              onChanged: (v) => setState(() => _donationType = v ?? 'whole_blood'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _volumeMl,
              decoration: const InputDecoration(labelText: 'Volume', prefixIcon: Icon(Icons.water_drop_outlined)),
              items: [
                // An older record may hold another volume; keep it selectable.
                for (final ml in {350, 450, widget.donation.volumeMl}) DropdownMenuItem(value: ml, child: Text('$ml ml')),
              ],
              onChanged: (v) => setState(() => _volumeMl = v),
            ),
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerLeft, child: StatusChip(label: 'Next eligible ${dateFormat.format(_nextEligibleDate)}', tone: ChipTone.info)),
            const SizedBox(height: 12),
            TextField(
              controller: _bagController,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Bag No',
                suffixIcon: IconButton(icon: const Icon(Icons.barcode_reader), tooltip: 'Scan blood bag', onPressed: () async {
                  final raw = await scanBagNo(context);
                  if (raw != null && mounted) _bagController.text = normaliseBagNo(raw) ?? raw;
                }),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _notesController, decoration: const InputDecoration(labelText: 'Notes (optional)'), maxLines: 2),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isSubmitting || offline || _volumeMl == null ? null : _save,
              child: _isSubmitting
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Save changes'),
            ),
          ],
        ),
    );
  }
}
