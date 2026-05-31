import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

class LatLngLite {
  final double lat;
  final double lng;
  const LatLngLite(this.lat, this.lng);
}

class GoogleGeocodingService {
  GoogleGeocodingService._();
  static final GoogleGeocodingService instance = GoogleGeocodingService._();

  static String _cacheKeyForAddress(String address) {
    // Compact key; SharedPreferences key length is limited.
    final b64 = base64UrlEncode(utf8.encode(address));
    final short = b64.length <= 40 ? b64 : b64.substring(0, 40);
    return 'geo_$short';
  }

  Future<LatLngLite?> geocodeAddress({
    required String apiKey,
    required String address,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final ck = _cacheKeyForAddress(address);
    final cached = prefs.getString(ck);
    if (cached != null) {
      final parts = cached.split(',');
      if (parts.length == 2) {
        final lat = double.tryParse(parts[0]);
        final lng = double.tryParse(parts[1]);
        if (lat != null && lng != null) return LatLngLite(lat, lng);
      }
    }

    final uri = Uri.https('maps.googleapis.com', '/maps/api/geocode/json', {
      'address': address,
      'key': apiKey,
    });

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 8));
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final body = await res
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 8));
      final jsonMap = json.decode(body) as Map<String, dynamic>;
      final status = jsonMap['status']?.toString() ?? '';
      if (status != 'OK') return null;
      final results = (jsonMap['results'] as List<dynamic>);
      if (results.isEmpty) return null;
      final loc =
          (results.first as Map<String, dynamic>)['geometry']?['location']
              as Map<String, dynamic>?;
      if (loc == null) return null;
      final lat = (loc['lat'] as num).toDouble();
      final lng = (loc['lng'] as num).toDouble();
      await prefs.setString(ck, '$lat,$lng');
      return LatLngLite(lat, lng);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
