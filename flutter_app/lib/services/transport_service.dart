import 'dart:convert';
import 'package:http/http.dart' as http;

class TransitStop {
  final String name;
  final double latitude;
  final double longitude;
  final String kind;
  final String? operatorName;
  const TransitStop({required this.name, required this.latitude, required this.longitude, required this.kind, this.operatorName});
}

/// OpenStreetMap transit-stop discovery only. This does not provide live arrivals.
class TransportService {
  static const _endpoints = <String>[
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
    'https://overpass.nchc.org.tw/api/interpreter',
  ];

  Future<http.Response> _request(String query) async {
    Object? lastError;
    for (final endpoint in _endpoints) {
      try {
        final response = await http.post(
          Uri.parse(endpoint),
          headers: const {'Accept': 'application/json', 'User-Agent': 'KarthikNYCTour/1.3'},
          body: {'data': query},
        ).timeout(const Duration(seconds: 35));
        if (response.statusCode == 200) return response;
        lastError = Exception('Overpass HTTP ${response.statusCode}');
        // Do not repeatedly hammer a rate-limited public endpoint.
        if (response.statusCode == 429 || response.statusCode == 503) {
          await Future.delayed(const Duration(seconds: 5));
          continue;
        }
        if (response.statusCode >= 400 && response.statusCode < 500) break;
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('OpenStreetMap transit data is temporarily unavailable: $lastError');
  }

  double? _coordinate(dynamic direct, dynamic center) {
    final value = direct ?? (center is Map ? center['lat'] : null);
    return value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '');
  }

  Future<List<TransitStop>> findNearby({
    required double latitude,
    required double longitude,
    int radiusMeters = 1200,
  }) async {
    if (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) {
      throw ArgumentError('Invalid search coordinates.');
    }
    final query = '[out:json][timeout:25];'
        '(node["highway"="bus_stop"](around:$radiusMeters,$latitude,$longitude);'
        'way["highway"="bus_stop"](around:$radiusMeters,$latitude,$longitude);'
        'node["public_transport"="platform"]["bus"="yes"](around:$radiusMeters,$latitude,$longitude);'
        'way["public_transport"="platform"]["bus"="yes"](around:$radiusMeters,$latitude,$longitude);'
        'node["railway"~"^(station|halt|tram_stop|subway_entrance)\$"](around:$radiusMeters,$latitude,$longitude);'
        'way["railway"~"^(station|halt|tram_stop)\$"](around:$radiusMeters,$latitude,$longitude);'
        'node["public_transport"="platform"]["train"="yes"](around:$radiusMeters,$latitude,$longitude);'
        'way["public_transport"="platform"]["train"="yes"](around:$radiusMeters,$latitude,$longitude););'
        'out center tags;';
    final response = await _request(query);
    final decoded = jsonDecode(response.body);
    if (decoded is! Map || decoded['elements'] is! List) {
      throw const FormatException('Transit data response was not a valid OpenStreetMap result.');
    }

    final unique = <String, TransitStop>{};
    for (final raw in decoded['elements'] as List) {
      if (raw is! Map) continue;
      final item = raw.cast<String, dynamic>();
      final tags = item['tags'] is Map
          ? (item['tags'] as Map).cast<String, dynamic>()
          : <String, dynamic>{};
      final center = item['center'];
      final lat = _coordinate(item['lat'], center);
      final lonValue = item['lon'] ?? (center is Map ? center['lon'] : null);
      final lon = lonValue is num ? lonValue.toDouble() : double.tryParse(lonValue?.toString() ?? '');
      if (lat == null || lon == null || lat < -90 || lat > 90 || lon < -180 || lon > 180) continue;

      final name = (tags['name'] ?? tags['ref'] ?? '').toString().trim();
      final kind = (tags['railway'] ?? tags['public_transport'] ?? tags['amenity'] ?? 'transit stop').toString();
      final stop = TransitStop(
        name: name.isEmpty ? 'Unnamed $kind' : name,
        latitude: lat,
        longitude: lon,
        kind: kind,
        operatorName: tags['operator']?.toString(),
      );
      final key = '${stop.name.toLowerCase()}|${lat.toStringAsFixed(5)}|${lon.toStringAsFixed(5)}';
      unique.putIfAbsent(key, () => stop);
    }
    return unique.values.toList()
      ..sort((a, b) {
        final an = a.name.toLowerCase();
        final bn = b.name.toLowerCase();
        return an.compareTo(bn);
      });
  }

  static const officialLinks = <String, String>{
    'NYC Subway and Bus': 'https://new.mta.info/',
    'PATH': 'https://www.panynj.gov/path/en/index.html',
    'NYC Ferry': 'https://www.ferry.nyc/',
    'NJ TRANSIT': 'https://www.njtransit.com/',
  };
}
