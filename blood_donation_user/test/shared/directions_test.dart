import 'package:blood_donation_user/shared/directions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const pin = GeoPoint(3.1579, 101.7117);
  const address = 'Pusat Darah Negara, Jalan Tun Razak, Kuala Lumpur';

  test('Waze and Google Maps go to the pin when there is one', () {
    expect(wazeUri(pin, address).toString(), 'https://waze.com/ul?ll=3.1579%2C101.7117&navigate=yes');
    expect(googleMapsUri(pin, address).queryParameters, {'api': '1', 'destination': '3.1579,101.7117'});
  });

  test('without a pin they search for the address instead', () {
    expect(wazeUri(const GeoPoint(0, 0), address).queryParameters, {'q': address, 'navigate': 'yes'});
    expect(googleMapsUri(null, address).queryParameters['destination'], address);
  });
}
