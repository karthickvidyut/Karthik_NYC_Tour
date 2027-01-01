import 'dart:convert';
import 'package:http/http.dart' as http;

class RestroomPlace {
  final String name;
  final double latitude;
  final double longitude;
  final String? address;
  final String? access;
  final String? fee;
  final String? openingHours;
  const RestroomPlace({required this.name, required this.latitude, required this.longitude, this.address, this.access, this.fee, this.openingHours});
  Map<String, dynamic> toJson() => {'name': name, 'latitude': latitude, 'longitude': longitude, 'address': address, 'access': access, 'fee': fee, 'openingHours': openingHours};
  factory RestroomPlace.fromJson(Map<String, dynamic> j) => RestroomPlace(name: j['name'] as String? ?? 'Public restroom', latitude: (j['latitude'] as num).toDouble(), longitude: (j['longitude'] as num).toDouble(), address: j['address'] as String?, access: j['access'] as String?, fee: j['fee'] as String?, openingHours: j['openingHours'] as String?);
}

class RestroomService {
  static const _endpoints = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
  ];
  Future<http.Response> _request(String query) async {
    Object? last;
    for (final endpoint in _endpoints) {
      try {
        final r = await http.post(Uri.parse(endpoint), headers: const {
            'Accept': 'application/json',
            'User-Agent': 'KarthikNYCTour/1.2 (nearby discovery)',
          }, body: {'data': query}).timeout(const Duration(seconds: 35));
        if (r.statusCode == 200) return r;
        last = 'HTTP ${r.statusCode}';
        if (r.statusCode == 429 || r.statusCode == 503) {
          final retryAfter = int.tryParse(r.headers['retry-after'] ?? '') ?? 10;
          await Future.delayed(Duration(seconds: retryAfter.clamp(10, 20).toInt()));
        }
      } catch (e) { last = e; }
    }
    throw Exception('Restroom search temporarily unavailable: $last');
  }

  Future<List<RestroomPlace>> findNearby({required double latitude, required double longitude, int radiusMeters = 2000}) async {
    // Exclude toilets explicitly tagged for customers/private use. Unknown access is retained but labelled unknown in UI.
    final q = '[out:json][timeout:25];(nwr["amenity"="toilets"]["access"!="private"]["access"!="no"]["access"!="customers"](around:$radiusMeters,$latitude,$longitude););out center tags;';
    final response = await _request(q);
    final decoded = jsonDecode(response.body);
    if (decoded is! Map || decoded['elements'] is! List) throw const FormatException('Invalid restroom search response.');
    final unique = <String, RestroomPlace>{};
    for (final raw in decoded['elements'] as List) {
      if (raw is! Map) continue;
      final item = raw.cast<String, dynamic>();
      final tags = item['tags'] is Map ? (item['tags'] as Map).cast<String, dynamic>() : <String, dynamic>{};
      final lat = item['lat'] ?? (item['center'] as Map?)?['lat'];
      final lon = item['lon'] ?? (item['center'] as Map?)?['lon'];
      if (lat is! num || lon is! num) continue;
      final access = tags['access']?.toString().toLowerCase();
      if (access == 'private' || access == 'no' || access == 'customers') continue;
      final name = (tags['name'] ?? tags['operator'] ?? '').toString().trim();
      final address = (tags['addr:full'] ?? [tags['addr:housenumber'], tags['addr:street'], tags['addr:city']].where((v) => v != null && v.toString().trim().isNotEmpty).join(' ')).toString();
      // Unnamed toilets are still usable if OSM provides a real street address; otherwise the exact map pin is shown.
      final displayName = name.isNotEmpty ? name : (address.isNotEmpty ? 'Public restroom' : 'Public restroom · map pin');
      final p = RestroomPlace(name: displayName, latitude: lat.toDouble(), longitude: lon.toDouble(), address: address.isEmpty ? null : address, access: access, fee: tags['fee']?.toString(), openingHours: tags['opening_hours']?.toString());
      unique.putIfAbsent('${p.name.toLowerCase()}|${p.latitude.toStringAsFixed(5)}|${p.longitude.toStringAsFixed(5)}', () => p);
    }
    return unique.values.toList();
  }
}
