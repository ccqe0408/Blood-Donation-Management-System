import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../config/theme.dart';
import '../../shared/offline.dart';

/// A strip across the top while the app cannot reach the server, so staff
/// at a venue with poor signal know the lists may be out of date and that a
/// donation will not save until the connection is back. Firestore says so
/// itself: a live query answered from the phone's cache is offline.
///
/// Wraps [child], the page, and tells it through [OfflineScope]. With [underStatusBar] the strip sits at the very
/// top of the screen, so it keeps clear of the phone's status bar itself and
/// the page below no longer needs to.
class ConnectionBanner extends StatefulWidget {
  final Widget child;
  final bool underStatusBar;
  const ConnectionBanner({super.key, required this.child, this.underStatusBar = false});

  @override
  State<ConnectionBanner> createState() => _ConnectionBannerState();
}

class _ConnectionBannerState extends State<ConnectionBanner> {
  /// The first answer often comes from the cache even when online; only a
  /// cache answer that lasts this long counts as offline.
  static const _grace = Duration(seconds: 3);

  StreamSubscription<QuerySnapshot>? _sub;
  Timer? _timer;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    _sub = FirebaseFirestore.instance
        .collection('emergencyAppeals')
        .where('status', isEqualTo: 'active')
        .limit(1)
        .snapshots(includeMetadataChanges: true)
        .listen((s) => _cached(s.metadata.isFromCache), onError: (_) {});
  }

  void _cached(bool fromCache) {
    _timer?.cancel();
    if (!fromCache) {
      if (_offline) setState(() => _offline = false);
      return;
    }
    _timer = Timer(_grace, () { if (mounted) setState(() => _offline = true); });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      OfflineLayout(offline: _offline, underStatusBar: widget.underStatusBar, child: widget.child);
}

/// The page with the strip above it while [offline]. The page keeps its place
/// in the tree either way: a form being filled in must not be emptied because
/// the signal dropped.
class OfflineLayout extends StatelessWidget {
  final bool offline;
  final bool underStatusBar;
  final Widget child;
  const OfflineLayout({super.key, required this.offline, this.underStatusBar = false, required this.child});

  @override
  Widget build(BuildContext context) {
    return OfflineScope(
      offline: offline,
      child: Column(children: [
        if (offline)
          Material(
            key: const ValueKey('offline-strip'),
            color: AppTheme.inkSecondary,
            child: SafeArea(
              top: underStatusBar,
              bottom: false,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(children: [
                  Icon(Icons.cloud_off, color: Colors.white, size: 16),
                  SizedBox(width: 8),
                  Expanded(child: Text(
                    'Offline. Lists may be out of date, and nothing can be saved until the connection is back.',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  )),
                ]),
              ),
            ),
          ),
        Expanded(
          key: const ValueKey('page'),
          child: MediaQuery.removePadding(context: context, removeTop: offline && underStatusBar, child: child),
        ),
      ]),
    );
  }
}
