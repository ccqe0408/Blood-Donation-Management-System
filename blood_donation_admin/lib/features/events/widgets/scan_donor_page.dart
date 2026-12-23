import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import 'donor_finder.dart';
import 'scanner_page.dart';

/// What staff chose on a scanned donor's card. Closing the card without
/// choosing goes back to the page the camera was opened from.
sealed class ScanChoice {
  const ScanChoice();
}

/// Back to the camera for the next donor.
class ScanNext extends ScanChoice {
  const ScanNext();
}

/// Open a page in the camera's place.
class ScanOpen extends ScanChoice {
  final String location;
  final Object? extra;
  const ScanOpen(this.location, {this.extra});
}

/// The camera, with a box for typing a number below it. A donor found slides
/// up as [card], which closes with a [ScanChoice].
class ScanDonorPage extends StatefulWidget {
  /// The event or blood bank the donors scanned here count towards.
  final String place;
  final Widget Function(UserModel donor) card;
  /// Why no more donors are scanned here, or null while they are. The camera
  /// goes, but a card already open stays until staff are done with its donor.
  final String? closed;
  const ScanDonorPage({super.key, required this.place, required this.card, this.closed});

  @override
  State<ScanDonorPage> createState() => _ScanDonorPageState();
}

class _ScanDonorPageState extends State<ScanDonorPage> {
  /// A code still in view after its card closed is not a new donor until it
  /// has been out of sight this long.
  static const _sameCode = Duration(seconds: 4);

  final _finder = GlobalKey<DonorFinderState>();
  bool _open = false;
  String? _last;
  DateTime _lastSeen = DateTime(0);

  void _onCode(String raw) {
    final now = DateTime.now();
    final who = DonorQr.read(raw, now).userId ?? raw;
    final again = who == _last && now.difference(_lastSeen) < _sameCode;
    _last = who;
    _lastSeen = now;
    if (!again && !_open) _finder.currentState?.read(raw);
  }

  Future<void> _found(UserModel donor) async {
    if (_open) return;
    _open = true;
    final choice = await showModalBottomSheet<ScanChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppTheme.ground,
      builder: (_) => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 24), child: widget.card(donor)),
    );
    _open = false;
    if (!mounted) return;
    switch (choice) {
      case ScanNext(): _lastSeen = DateTime.now();
      case ScanOpen(:final location, :final extra): context.pushReplacement(location, extra: extra);
      case null: context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.closed != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Scan donor')),
        body: Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock_clock_outlined, size: 40, color: AppTheme.muted),
            const SizedBox(height: 12),
            Text(widget.closed!, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: () => context.pop(), child: const Text('Back to the event')),
          ]),
        )),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Scan donor')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Text('At ${widget.place}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w500, color: AppTheme.ink)),
        ),
        Expanded(child: CameraView(formats: const [BarcodeFormat.qrCode], onCode: _onCode)),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Point the camera at My QR Code in the donor app. No phone? Type the number from their card.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: AppTheme.muted)),
              const SizedBox(height: 12),
              DonorFinder(key: _finder, onFound: _found, withScanButton: false),
            ]),
          ),
        ),
      ]),
    );
  }
}
