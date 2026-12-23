import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../models/models.dart';
import '../repositories/deferral_repository.dart';
import '../repositories/repositories.dart';

/// Keeps the signed-in donor's [DonorStanding] for every page below it, so
/// Home, the event list, booking and pledging all answer "may I donate?" the
/// same way. Deferrals and limits are read again whenever staff change the
/// donor's limit, and each time the donor returns to the app.
class DonorStandingHost extends StatefulWidget {
  final String userId;
  final Widget child;
  const DonorStandingHost({super.key, required this.userId, required this.child});

  @override
  State<DonorStandingHost> createState() => DonorStandingHostState();
}

class DonorStandingHostState extends State<DonorStandingHost> with WidgetsBindingObserver {
  StreamSubscription<UserModel?>? _userSub;
  StreamSubscription<List<DonationRecordModel>>? _recordSub;
  StreamSubscription<void>? _limitSub;

  UserModel? _user;
  List<DonationRecordModel>? _records;
  bool _recordsFailed = false;
  ({List<Deferral> deferrals, DonorLimit limit})? _checks;
  bool _checksFailed = false;
  Future<void>? _checking;

  static const _timeout = Duration(seconds: 10);

  /// Null while it is first being worked out.
  DonorStanding? get standing {
    final user = _user;
    if (user == null || (_records == null && !_recordsFailed) || (_checks == null && !_checksFailed)) return null;
    return DonorStanding(
      user: user,
      records: _records ?? const [],
      deferrals: _checks?.deferrals ?? const [],
      limit: _checks?.limit ?? DonorLimit.none,
      confirmed: !_recordsFailed && !_checksFailed,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listen();
  }

  @override
  void didUpdateWidget(DonorStandingHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId == widget.userId) return;
    _user = null;
    _records = null;
    _checks = null;
    _checksFailed = false;
    _listen();
  }

  void _listen() {
    _limitSub?.cancel();
    _userSub?.cancel();
    _userSub = context.read<UserRepository>().userStream(widget.userId).listen((user) {
      if (!mounted || user == null) return;
      final before = _user;
      setState(() => _user = user);
      if (before == null) refresh();
      // The blood bank may correct a wrong IC, and the limit goes by the IC.
      if (before?.identityId != user.identityId) _listenToLimit(user);
    }, onError: (Object e) => debugPrint('Standing: profile could not be read: $e'));
    _listenToRecords();
  }

  void _listenToRecords() {
    _recordSub?.cancel();
    _recordsFailed = false;
    _recordSub = context.read<DonationRepository>().userDonationsStream(widget.userId).listen((records) {
      if (mounted) {
        setState(() {
          _records = records;
          _recordsFailed = false;
        });
      }
    }, onError: (Object e) {
      debugPrint('Standing: donations could not be read: $e');
      if (mounted) setState(() => _recordsFailed = true);
    });
  }

  void _listenToLimit(UserModel user) {
    _limitSub?.cancel();
    if (user.icPassport.isEmpty) return;
    _limitSub = context.read<DeferralRepository>().limitChanges(user.identityId).listen((_) async {
      // A reading already under way may have started before this change.
      await _checking;
      if (mounted) await refresh();
    }, onError: (Object e) => debugPrint('Standing: limit changes could not be followed: $e'));
  }

  /// Reads the deferrals and limits again and returns where the donor stands.
  Future<DonorStanding?> refresh() async {
    if (_recordsFailed) _listenToRecords();
    await (_checking ??= _check().whenComplete(() => _checking = null));
    return standing;
  }

  Future<void> _check() async {
    final user = _user;
    if (user == null) return;
    final repo = context.read<DeferralRepository>();
    try {
      final (deferrals, limit) = await (
        repo.activeDeferrals(user.id),
        user.icPassport.isEmpty ? Future.value(DonorLimit.none) : repo.limit(user.identityId),
      ).wait.timeout(_timeout);
      if (!mounted) return;
      setState(() {
        _checks = (deferrals: deferrals, limit: limit);
        _checksFailed = false;
      });
    } catch (e) {
      debugPrint('Standing: deferrals or limits could not be read: $e');
      if (mounted) setState(() => _checksFailed = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _userSub?.cancel();
    _recordSub?.cancel();
    _limitSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DonorStandingScope._(host: this, standing: standing, child: widget.child);
}

class DonorStandingScope extends InheritedWidget {
  final DonorStandingHostState _host;
  final DonorStanding? standing;
  const DonorStandingScope._({required DonorStandingHostState host, required this.standing, required super.child}) : _host = host;

  /// Where the donor stands, rebuilding when it changes; null while loading.
  static DonorStanding? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DonorStandingScope>()?.standing;

  /// The newest answer from the server, for the moment of booking or pledging.
  static Future<DonorStanding?> refresh(BuildContext context) async =>
      context.getInheritedWidgetOfExactType<DonorStandingScope>()?._host.refresh();

  @override
  bool updateShouldNotify(DonorStandingScope old) => true;
}
