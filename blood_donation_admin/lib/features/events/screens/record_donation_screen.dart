import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';
import '../../../config/formats.dart';
import '../../../config/errors.dart';
import '../../../config/theme.dart';
import '../../../config/constants.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/offline.dart';
import '../../../shared/stream_view.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';
import '../../emergency/widgets/appeal_number.dart';
import '../widgets/defer_donor_dialog.dart';
import '../widgets/donor_finder.dart';
import '../widgets/donor_hero_card.dart';
import '../widgets/donor_status_card.dart';
import '../widgets/not_today_card.dart';
import '../widgets/reason_dialog.dart';
import '../widgets/scanner_page.dart';
import '../widgets/screening_fields.dart';

/// Records a donation at an event, or - with [appealId] - at the blood bank of
/// an appeal, where it counts towards the appeal's units. Staff can instead
/// defer a donor who cannot give blood today. The donor, [userId], was scanned
/// or picked from a list; only a late or paper record, entered after the
/// event, looks them up here. [bloodType] is what a donor without one on file has just said.
class RecordDonationScreen extends StatelessWidget {
  final String? eventId;
  final String? appealId;
  final String? userId;
  final String? bloodType;
  const RecordDonationScreen({super.key, this.eventId, this.appealId, this.userId, this.bloodType});

  static const _noDonor = Center(child: Padding(
    padding: EdgeInsets.all(24),
    child: Text('Go back and scan the donor, or tap their name on the list.', textAlign: TextAlign.center),
  ));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(appealId != null ? 'Record appeal donation' : 'Record donation')),
      body: appealId != null
          ? StreamView<AppealModel?>(
              stream: () => context.read<AppealRepository>().appealStream(appealId!),
              builder: (context, appeal) => appeal == null
                  ? const Center(child: Text('This appeal no longer exists.'))
                  : userId == null
                      ? _noDonor
                      : Column(children: [
                          _AppealStrip(appeal),
                          Expanded(child: _RecordForm(place: _Place.appeal(appeal), userId: userId, bloodType: bloodType)),
                        ]),
            )
          : StreamView<EventModel?>(
              stream: () => context.read<EventRepository>().eventStream(eventId!),
              builder: (context, event) {
                if (event == null) return const Center(child: Text('This event no longer exists.'));
                final now = DateTime.now();
                // Afterwards is fine: that is how late and paper records get in.
                if (event.startTime.isAfter(now) && !event.runsOn(now)) {
                  return ListView(padding: const EdgeInsets.all(16), children: [NotTodayCard(event: event)]);
                }
                if (userId == null && event.derivedStatus != 'completed') return _noDonor;
                return _RecordForm(place: _Place.event(event), userId: userId);
              },
            ),
    );
  }
}

/// Which appeal the donation counts towards, always in view.
class _AppealStrip extends StatelessWidget {
  final AppealModel appeal;
  const _AppealStrip(this.appeal);

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: AppTheme.night,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(children: [
          BloodTypeTag(appeal.bloodType, urgent: true, height: 34),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(appeal.hospital, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Colors.white)),
            AppealNumber(appeal: appeal),
          ])),
        ]),
      );
}

/// Where the donation is given. An appeal donation has no event: the id is
/// empty and the name is the blood bank.
class _Place {
  final String eventId, name, location;
  final DateTime earliestDay;
  final DateTime? start, end;
  final AppealModel? appeal;

  _Place.event(EventModel e)
      : eventId = e.id, name = e.name, location = e.locationName,
        earliestDay = DateUtils.dateOnly(e.startTime), start = e.startTime, end = e.endTime, appeal = null;

  _Place.appeal(AppealModel a)
      : eventId = '', name = a.hospital, location = a.hospitalAddress,
        earliestDay = DateUtils.dateOnly(a.createdAt), start = null, end = null, appeal = a;

  bool get atEvent => appeal == null;
}

class _RecordForm extends StatefulWidget {
  final _Place place;
  final String? userId;
  final String? bloodType;
  const _RecordForm({required this.place, this.userId, this.bloodType});
  @override
  State<_RecordForm> createState() => _RecordFormState();
}

class _RecordFormState extends State<_RecordForm> {
  final _notes = TextEditingController();
  final _bag = TextEditingController();
  final _screening = ScreeningInput();
  UserModel? _donor;
  /// Looked up again for each donor and day; null while it is being checked.
  DonorStatus? _status;
  Object? _statusError;
  String _bloodType = '';
  String _donationType = 'whole_blood';
  int? _volumeMl;
  bool _busy = false;
  Object? _openError;

  /// The day the donation was given: today, or an earlier day when a paper
  /// record is entered afterwards.
  late DateTime _day;

  _Place get _place => widget.place;
  DateTime get _today => DateUtils.dateOnly(DateTime.now());
  DateTime get _donationDate => DonationRecordModel.timeOnDay(_day, DateTime.now(), from: _place.start, until: _place.end);

  @override
  void initState() {
    super.initState();
    // At an event that is over, a donation entered now was given on its day.
    final end = _place.end;
    _day = end != null && DateUtils.dateOnly(end).isBefore(_today) ? DateUtils.dateOnly(end) : _today;
    // The weight measured decides the bag, for whole blood.
    _screening.weight.addListener(() {
      final suggested = DonationRecordModel.suggestedVolumeMl(_screening.weightKg);
      if (suggested != null && suggested != _volumeMl) setState(() => _volumeMl = suggested);
    });
    _screening.addListener(() => setState(() {}));
    _bag.addListener(() => setState(() {}));
    _notes.addListener(() => setState(() {}));
    if (widget.userId != null) _open(widget.userId!);
  }

  @override
  void dispose() {
    _notes.dispose();
    _bag.dispose();
    _screening.dispose();
    super.dispose();
  }

  Future<void> _open(String userId) async {
    setState(() => _openError = null);
    try {
      final donor = await context.read<UserRepository>().getUserById(userId);
      if (!mounted || _donor != null) return;
      donor == null ? setState(() => _openError = Exception('This donor has deleted their account.')) : _select(donor);
    } catch (e) {
      if (mounted) setState(() => _openError = e);
    }
  }

  void _select(UserModel donor) {
    _clear();
    setState(() { _donor = donor; _bloodType = donor.bloodType.isEmpty ? widget.bloodType ?? '' : donor.bloodType; _openError = null; });
    _screening.startFor(donor);
    _check();
  }

  void _clear() {
    _screening.startFor(null);
    _bag.clear();
    _notes.clear();
    setState(() { _donor = null; _status = null; _statusError = null; _bloodType = ''; _volumeMl = null; });
  }

  /// Whether the donor may give blood on the chosen day, from the server.
  Future<void> _check() async {
    final donor = _donor!, day = _day;
    setState(() { _status = null; _statusError = null; });
    try {
      final status = await _lookUp(donor);
      if (mounted && _donor?.id == donor.id && _day == day) setState(() => _status = status);
    } catch (e) {
      if (mounted && _donor?.id == donor.id) setState(() => _statusError = e);
    }
  }

  Future<DonorStatus> _lookUp(UserModel donor) => context.read<OnSiteRepository>().statusOf(donor, on: _donationDate);

  /// Already given blood here: recording it twice is a mistake.
  bool _isRecorded(DonorStatus status) => status.entries.donations.any((d) =>
      d.status != 'cancelled' && (_place.atEvent ? d.eventId == _place.eventId : d.appealId == _place.appeal!.id));

  Future<void> _pickDay() async {
    final earliest = _place.earliestDay.isAfter(_today) ? _today : _place.earliestDay;
    final picked = await showDatePicker(context: context, initialDate: _day, firstDate: earliest, lastDate: _today);
    if (picked == null || !mounted) return;
    setState(() => _day = picked);
    _check();
  }

  Future<void> _scanBag() async {
    final raw = await scanBagNo(context);
    if (raw != null && mounted) _bag.text = normaliseBagNo(raw) ?? raw;
  }

  /// When the bag chosen is too large for the weight just measured.
  String? get _volumeWarning {
    final weight = _screening.weightKg;
    if (weight == null || _volumeMl == null || _donationType != 'whole_blood') return null;
    final suggested = DonationRecordModel.suggestedVolumeMl(weight)!;
    return _volumeMl! > suggested ? 'At ${PreDonationCheck.show(weight)} kg the donor should give $suggested ml, not $_volumeMl ml.' : null;
  }

  /// Entering late or paper records one after another, the form clears for the next
  /// donor, keeping the date and donation type; with a donor chosen before the
  /// form opened, it closes and staff are back where they were.
  bool get _onPaper => widget.userId == null;
  void _done() => _onPaper ? _clear() : context.pop();

  Future<void> _defer([List<({String reason, String message})> problems = const []]) async {
    setState(() => _busy = true);
    final done = await deferDonor(
      context, donor: _donor!, eventId: _place.eventId, appealId: _place.appeal?.id,
      reason: problems.firstOrNull?.reason,
      notes: problems.isEmpty ? null : problems.map((p) => p.message).join(' '),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) _done();
  }

  Future<void> _submit(PreDonationCheck check, String bagNo) async {
    final donor = _donor!, volume = _volumeMl!;
    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return;
    final messenger = ScaffoldMessenger.of(context);
    final donations = context.read<DonationRepository>();
    setState(() => _busy = true);
    try {
      // Asked again: another desk may have recorded or deferred them meanwhile.
      final status = await _lookUp(donor);
      if (!mounted) return;
      setState(() => _status = status);
      if (_isRecorded(status) || status.switchedOff) return;
      // The weight was measured a moment ago: what the profile says no longer matters.
      final issues = [
        if (status.problemBesidesWeight != null) status.problemBesidesWeight!,
        ...check.problems.map((p) => p.message),
      ];
      String? reason;
      if (issues.isNotEmpty) {
        reason = await showReasonDialog(
          context,
          title: 'This donor should not donate',
          message: '${issues.join('\n')}\n\nTo record this donation anyway, say why.',
          confirmLabel: 'Record anyway',
          suggestions: const ['Checked by the medical officer', 'Donor showed proof', 'Donation had already been given'],
        );
        if (reason == null || !mounted) return;
      }
      final date = _donationDate;
      await donations.createDonationRecord(DonationRecordModel(
        id: FirebaseFirestore.instance.collection('donationRecords').doc().id,
        userId: donor.id, eventId: _place.eventId, bloodType: _bloodType, volumeMl: volume,
        donationDate: date, location: _place.location, eventName: _place.name,
        donationType: _donationType, nextEligibleDate: DonationRecordModel.calculateNextEligible(date, _donationType),
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        recordedBy: auth.userId, createdAt: DateTime.now(), appealId: _place.appeal?.id,
        eligibilityIssue: issues.isEmpty ? null : issues.join(' '), overrideReason: reason,
        weightKg: check.weightKg, haemoglobin: check.haemoglobin, bpSystolic: check.systolic, bpDiastolic: check.diastolic,
        bagNo: bagNo,
      ));
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Donation recorded for ${donor.fullName}${_onPaper ? '. Ready for the next donor.' : ''}')));
      _done();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Not recorded. ${friendlyError(e)}'), backgroundColor: AppTheme.error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final donor = _donor, status = _status;
    return ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 24), children: [
      if (_place.atEvent) ...[
        Text('${_place.location} · ${_place.name}', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 12),
      ],
      if (_onPaper) ...[DonorFinder(onFound: _select), const SizedBox(height: 16)],
      if (_openError != null) CPlusCard(child: LoadError(error: _openError!, onRetry: () => _open(widget.userId!))),
      if (donor != null) ...[
        DonorHeroCard(donor: donor),
        const SizedBox(height: 12),
        if (_statusError != null)
          CPlusCard(child: LoadError(error: _statusError!, onRetry: _check))
        else if (status == null)
          const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
        else ...[
          DonorStatusCard(status),
          if (_isRecorded(status)) ...[
            const SizedBox(height: 12),
            CPlusCard(child: Text('A donation is already recorded for this donor ${_place.atEvent ? 'at this event' : 'for this appeal'}. '
                'To correct it, open that record.')),
          ] else if (!status.switchedOff) ...[
            const SizedBox(height: 20),
            ..._form(donor),
          ],
        ],
      ],
    ]);
  }

  List<Widget> _form(UserModel donor) {
    final offline = OfflineScope.of(context);
    final check = _screening.check(_donationType);
    final problems = check?.problems ?? const [];
    final bagNo = normaliseBagNo(_bag.text);
    final appeal = _place.appeal;
    final wrongType = appeal != null && !appeal.accepts(_bloodType);
    final ready = check != null && bagNo != null && _volumeMl != null && !wrongType;
    return [
      ScreeningFields(input: _screening, donor: donor),
      if (problems.isNotEmpty) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.crimsonSoft, borderRadius: BorderRadius.circular(AppTheme.radiusCard), border: Border.all(color: AppTheme.crimson)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Should not donate today', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.crimson)),
            for (final p in problems) Padding(padding: const EdgeInsets.only(top: 4), child: Text(p.message, style: const TextStyle(color: AppTheme.ink))),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _busy || offline ? null : () => _defer(problems),
              icon: const Icon(Icons.do_not_disturb_on_outlined),
              label: const Text('Defer for this reason'),
            ),
          ]),
        ),
      ],
      const SizedBox(height: 20),
      const SectionHeader('Donation'),
      TextField(
        controller: _bag,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          labelText: 'Bag No',
          helperText: 'The lab finds this donation by it.',
          errorText: _bag.text.isNotEmpty && bagNo == null ? 'Letters and digits, 4 to 30 of them' : null,
          suffixIcon: IconButton(icon: const Icon(Icons.barcode_reader), tooltip: 'Scan blood bag', onPressed: _scanBag),
        ),
      ),
      const SizedBox(height: 12),
      // A type the lab has confirmed stands on the card above.
      if (!donor.bloodTypeConfirmed)
        DropdownButtonFormField<String>(
          // Keyed by donor: initialValue is read once, so picking another
          // donor would otherwise leave the last donor's blood type showing.
          key: ValueKey(donor.id),
          initialValue: _bloodType,
          decoration: const InputDecoration(labelText: 'Blood type', helperText: 'Self-reported until the lab confirms it'),
          items: [
            const DropdownMenuItem(value: '', child: Text('Not known')),
            for (final t in AppConstants.bloodTypes) DropdownMenuItem(value: t, child: Text(t)),
          ],
          onChanged: (v) => setState(() => _bloodType = v ?? ''),
        ),
      if (wrongType) ...[
        const SizedBox(height: 8),
        Text(
          '${_bloodType.isEmpty ? 'An unknown blood type' : '$_bloodType blood'} cannot be used for this ${appeal.bloodType} appeal. '
          'Record it at an event instead.',
          style: const TextStyle(color: AppTheme.crimson),
        ),
      ] else if (appeal != null && !donor.bloodTypeConfirmed) ...[
        const SizedBox(height: 8),
        const Text(
          'This blood type is self-reported and awaits the lab. If the lab finds a type this appeal cannot use, '
          'the donation stops counting towards it.',
          style: TextStyle(color: AppTheme.wait),
        ),
      ],
      const SizedBox(height: 12),
      // Never hidden among the details below.
      if (_volumeWarning != null)
        Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_volumeWarning!, style: const TextStyle(color: AppTheme.crimson))),
      CPlusCard(padding: EdgeInsets.zero, child: ExpansionTile(
        shape: const Border(),
        title: const Text('More details'),
        subtitle: Text([
          _donationType == 'component' ? 'Component' : 'Whole blood',
          _volumeMl == null ? 'volume by weight' : '$_volumeMl ml',
          _day == _today ? 'today' : AppFormats.date.format(_day),
          if (_notes.text.trim().isNotEmpty) 'with notes',
        ].join(' · ')),
        childrenPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: _details(donor),
      )),
      const SizedBox(height: 24),
      ElevatedButton(
        onPressed: _busy || offline || !ready ? null : () => _submit(check, bagNo),
        child: _busy
            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Text(problems.isNotEmpty ? 'Record anyway' : (_onPaper ? 'Record and next donor' : 'Record donation')),
      ),
      if (offline)
        const PaperNotice()
      else if (!ready && !wrongType)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Fill in the measurements and the bag number first.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: AppTheme.muted)),
        ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: _busy || offline ? null : _defer,
        icon: const Icon(Icons.do_not_disturb_on_outlined),
        label: const Text('Defer (cannot donate today)'),
      ),
    ];
  }

  /// Filled in already: whole blood, the volume the weight calls for, today.
  List<Widget> _details(UserModel donor) => [
      DropdownButtonFormField<String>(
        initialValue: _donationType,
        decoration: const InputDecoration(labelText: 'Donation type'),
        items: const [
          DropdownMenuItem(value: 'whole_blood', child: Text('Whole blood')),
          DropdownMenuItem(value: 'component', child: Text('Component')),
        ],
        onChanged: (v) => setState(() => _donationType = v ?? 'whole_blood'),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<int>(
        // Keyed by the value too, so the bag the weight calls for shows.
        key: ValueKey('volume-${donor.id}-$_volumeMl'),
        initialValue: _volumeMl,
        decoration: const InputDecoration(
          labelText: 'Volume',
          helperText: '350 ml for donors of 45 to 50 kg, 450 ml above 50 kg', helperMaxLines: 2,
        ),
        items: const [
          DropdownMenuItem(value: 350, child: Text('350 ml')),
          DropdownMenuItem(value: 450, child: Text('450 ml')),
        ],
        onChanged: (v) => setState(() => _volumeMl = v),
      ),
      const SizedBox(height: 12),
      InkWell(
        onTap: _pickDay,
        child: InputDecorator(
          decoration: const InputDecoration(labelText: 'Donation date', suffixIcon: Icon(Icons.edit_calendar_outlined)),
          child: Text(_day == _today ? 'Today, ${AppFormats.date.format(_day)}' : AppFormats.date.format(_day)),
        ),
      ),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: StatusChip(
          label: 'Next eligible ${AppFormats.date.format(DonationRecordModel.calculateNextEligible(_donationDate, _donationType))}',
          tone: ChipTone.info,
        ),
      ),
      const SizedBox(height: 12),
      TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Notes (optional)'), maxLines: 2),
    ];
}
