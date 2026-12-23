import 'dart:async';
import 'package:flutter/material.dart';

/// Builds again as each of [times] passes, and at midnight, so a page left
/// open never shows what was true an hour ago: an event ends on screen at the
/// minute it ends. Timers stand still while the phone sleeps, so coming back
/// to the app builds again too.
class RebuildAt extends StatefulWidget {
  final Iterable<DateTime> times;
  final WidgetBuilder builder;
  const RebuildAt({super.key, required this.times, required this.builder});

  @override
  State<RebuildAt> createState() => _RebuildAtState();
}

class _RebuildAtState extends State<RebuildAt> with WidgetsBindingObserver {
  /// A browser cannot hold a timer of more than about 24 days.
  static const _longest = Duration(hours: 1);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _wait();
  }

  @override
  void didUpdateWidget(RebuildAt old) {
    super.didUpdateWidget(old);
    _wait();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _again();
  }

  void _again() {
    setState(() {});
    _wait();
  }

  void _wait() {
    _timer?.cancel();
    final now = DateTime.now();
    final next = [DateTime(now.year, now.month, now.day + 1), ...widget.times]
        .where((t) => !t.isBefore(now))
        .reduce((a, b) => a.isBefore(b) ? a : b);
    // A moment after, so the time has surely passed.
    final left = next.difference(now) + const Duration(milliseconds: 50);
    _timer = Timer(left < _longest ? left : _longest, _again);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
