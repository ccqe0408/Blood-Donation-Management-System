import 'package:blood_donation_admin/features/events/widgets/scanner_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

void main() {
  // BUG-10: on Android, mobile_scanner 4 cannot start the camera when given an
  // empty list of formats; "every kind" must be sent as no list at all.
  test('an empty list of formats asks the camera for every kind', () {
    expect(scannerFormats(const []), isNull);
  });

  test('a list of formats is passed on as it is', () {
    expect(scannerFormats(const [BarcodeFormat.qrCode]), [BarcodeFormat.qrCode]);
  });
}
