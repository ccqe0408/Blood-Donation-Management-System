import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../config/theme.dart';

/// Opens the camera and returns the first code it reads, or null when staff
/// go back to type it instead.
Future<String?> scanCode(BuildContext context, {required String title, required String hint, required List<BarcodeFormat> formats}) =>
    Navigator.of(context, rootNavigator: true).push<String>(MaterialPageRoute(builder: (_) => _ScannerPage(title: title, hint: hint, formats: formats)));

Future<String?> scanDonorQr(BuildContext context) => scanCode(
      context,
      title: 'Scan donor QR code',
      hint: 'Point the camera at My QR Code in the donor app.',
      formats: const [BarcodeFormat.qrCode],
    );

Future<String?> scanBagNo(BuildContext context) => scanCode(
      context,
      title: 'Scan blood bag',
      hint: 'Point the camera at the barcode with the bag number.',
      // Empty means every kind: suppliers print different barcodes.
      formats: const [],
    );

class _ScannerPage extends StatefulWidget {
  final String title;
  final String hint;
  final List<BarcodeFormat> formats;
  const _ScannerPage({required this.title, required this.hint, required this.formats});
  @override
  State<_ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<_ScannerPage> {
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        Expanded(child: CameraView(formats: widget.formats, onCode: (raw) {
          if (_done) return;
          _done = true;
          Navigator.of(context).pop(raw);
        })),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(widget.hint, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted)),
        ),
      ]),
    );
  }
}

/// The formats to hand to the camera: an empty list means every kind, which
/// must be sent as null. On Android, mobile_scanner 4 cannot start the camera
/// with an empty list (BUG-10).
List<BarcodeFormat>? scannerFormats(List<BarcodeFormat> formats) => formats.isEmpty ? null : formats;

/// The camera picture with a torch button. [onCode] hears the same code many
/// times a second while it stays in view.
class CameraView extends StatefulWidget {
  final List<BarcodeFormat> formats;
  final ValueChanged<String> onCode;
  const CameraView({super.key, required this.formats, required this.onCode});
  @override
  State<CameraView> createState() => _CameraViewState();
}

class _CameraViewState extends State<CameraView> {
  late final _camera = MobileScannerController(formats: scannerFormats(widget.formats));

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  static String _problem(MobileScannerException e) => switch (e.errorCode) {
        MobileScannerErrorCode.permissionDenied => "The app may not use the camera. Allow it in the phone's settings, or type the number.",
        MobileScannerErrorCode.unsupported => 'This device has no camera the app can use. Type the number instead.',
        _ => 'The camera could not be started. Type the number instead.',
      };

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        MobileScanner(
          controller: _camera,
          errorBuilder: (context, error, _) => Center(
            child: Padding(padding: const EdgeInsets.all(24), child: Text(_problem(error), textAlign: TextAlign.center)),
          ),
          onDetect: (capture) {
            final raw = capture.barcodes.firstOrNull?.rawValue;
            if (raw != null) widget.onCode(raw);
          },
        ),
        Positioned(
          top: 12, right: 12,
          child: IconButton.filled(
            style: IconButton.styleFrom(backgroundColor: const Color(0x66000000), foregroundColor: Colors.white),
            icon: const Icon(Icons.flashlight_on_outlined), tooltip: 'Torch', onPressed: () => _camera.toggleTorch(),
          ),
        ),
      ]);
}
