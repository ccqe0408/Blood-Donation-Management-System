import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show GeoPoint;
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Why the device's position could not be had.
enum LocationProblem {
  /// The donor has not allowed it, or not this time; they can be asked again.
  denied,

  /// Refused for good: only the phone's or browser's settings can change it.
  blocked,

  /// Location is switched off for the whole device.
  off,

  /// Allowed and on, but no position came.
  unavailable,
}

/// Finds the device's position, asking for permission first unless [ask] is
/// false. Exactly one of the two results is null.
///
/// Location is optional in this app (it is only used to show distances and
/// centre maps), so a failure must not stop the screen, but it is always
/// logged instead of being silently ignored.
Future<(Position?, LocationProblem?)> locate({bool ask = true}) async {
  (Position?, LocationProblem?) failed(LocationProblem problem, Object why) {
    debugPrint('Location: $problem ($why)');
    return (null, problem);
  }

  try {
    // On Android, asking for a position while location is off shows the
    // system's "turn on location" dialog, and closing it resumes the app. A
    // check made on resuming must not ask again, or the dialog never ends.
    if (!ask && !await Geolocator.isLocationServiceEnabled()) {
      return failed(LocationProblem.off, 'location service off');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && ask) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) return failed(LocationProblem.denied, permission);
    if (permission == LocationPermission.deniedForever) return failed(LocationProblem.blocked, permission);
    return (await Geolocator.getCurrentPosition(timeLimit: const Duration(seconds: 20)), null);
  } on LocationServiceDisabledException catch (e) {
    return failed(LocationProblem.off, e);
  } on PermissionDeniedException catch (e) {
    return failed(LocationProblem.denied, e);
  } catch (e) {
    return failed(LocationProblem.unavailable, e);
  }
}

/// The device position, or null if it cannot be obtained.
Future<Position?> getCurrentPositionOrNull() async => (await locate()).$1;

/// Kilometres from [from] to [to]; null when either is not known. Older
/// appeals were saved without a place, at 0,0.
double? kmBetween(Position? from, GeoPoint to) => from == null || (to.latitude == 0 && to.longitude == 0)
    ? null
    : Geolocator.distanceBetween(from.latitude, from.longitude, to.latitude, to.longitude) / 1000;

/// 4.2 km, but 37 km.
String kmText(double km) => '${km.toStringAsFixed(km < 10 ? 1 : 0)} km';
