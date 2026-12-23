import 'package:flutter/material.dart';
import '../config/theme.dart';

/// Whether the app can reach the server, for screens that must not let staff
/// start something that cannot be saved. Supplied by the ConnectionBanner.
class OfflineScope extends InheritedWidget {
  final bool offline;
  const OfflineScope({super.key, required this.offline, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<OfflineScope>()?.offline ?? false;

  @override
  bool updateShouldNotify(OfflineScope old) => old.offline != offline;
}

/// Beside greyed-out buttons: what to do instead while there is no connection.
class PaperNotice extends StatelessWidget {
  const PaperNotice({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          "No connection. Write it on paper, then enter it with that day's date once back online.",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: AppTheme.crimson),
        ),
      );
}
