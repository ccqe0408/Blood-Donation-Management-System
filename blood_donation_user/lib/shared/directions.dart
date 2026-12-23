import 'package:cloud_firestore/cloud_firestore.dart';

/// Where to send the donor: the pin when it is set, else the address as a
/// search (older appeals were saved without a pin, at 0,0).
String _destination(GeoPoint? point, String address) =>
    point != null && (point.latitude != 0 || point.longitude != 0)
        ? '${point.latitude},${point.longitude}'
        : address;

/// Opens Waze if it is installed, else its web page offers to get it.
Uri wazeUri(GeoPoint? point, String address) {
  final dest = _destination(point, address);
  return dest == address
      ? Uri.https('waze.com', '/ul', {'q': address, 'navigate': 'yes'})
      : Uri.https('waze.com', '/ul', {'ll': dest, 'navigate': 'yes'});
}

/// Opens Google Maps with directions if it is installed, else in the browser.
Uri googleMapsUri(GeoPoint? point, String address) =>
    Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': _destination(point, address)});

