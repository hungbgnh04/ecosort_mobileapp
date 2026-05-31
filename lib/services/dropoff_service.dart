import 'dart:math';

import 'package:geolocator/geolocator.dart';

import '../config/maps_config.dart';
import '../data/dropoff_points_hanoi.dart';
import 'google_geocoding_service.dart';

class NearestDropoff {
  final DropoffPoint point;
  final LatLngLite location;
  final double distanceMeters;
  const NearestDropoff({
    required this.point,
    required this.location,
    required this.distanceMeters,
  });
}

class DropoffService {
  DropoffService._();
  static final DropoffService instance = DropoffService._();

  Future<Position?> getCurrentPositionSafe() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return null;

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever)
        return null;

      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.low,
      ).timeout(const Duration(seconds: 5));
    } catch (_) {
      return null;
    }
  }

  static double _haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const r = 6371000.0;
    final dLat = _deg2rad(lat2 - lat1);
    final dLon = _deg2rad(lon2 - lon1);
    final a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_deg2rad(lat1)) *
            cos(_deg2rad(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return r * c;
  }

  static double _deg2rad(double deg) => deg * (pi / 180.0);

  /// Finds nearest drop-off point among the built-in Hanoi list.
  ///
  /// Returns null when:
  /// - missing MapsConfig.googleMapsApiKey (needed for geocoding), OR
  /// - location service disabled / permission denied, OR
  /// - geocoding fails for all points.
  Future<NearestDropoff?> findNearestHanoi() async {
    final apiKey = MapsConfig.googleMapsApiKey;
    if (apiKey.trim().isEmpty) return null;

    final pos = await getCurrentPositionSafe();
    if (pos == null) return null;

    NearestDropoff? best;
    for (final p in hanoiDropoffPoints) {
      final ll = await GoogleGeocodingService.instance.geocodeAddress(
        apiKey: apiKey,
        address: p.address,
      );
      if (ll == null) continue;
      final d = _haversineMeters(pos.latitude, pos.longitude, ll.lat, ll.lng);
      if (best == null || d < best.distanceMeters) {
        best = NearestDropoff(point: p, location: ll, distanceMeters: d);
      }
    }
    return best;
  }
}
