import 'dart:convert';
import 'package:http/http.dart' as http;

class PhotoSpot {
  final String name;
  final double latitude;
  final double longitude;
  final String type;
  final String? address;
  final String? description;
  const PhotoSpot({required this.name, required this.latitude, required this.longitude, required this.type, this.address, this.description});
  Map<String, dynamic> toJson() => {'name': name, 'latitude': latitude, 'longitude': longitude, 'type': type, 'address': address, 'description': description};
  factory PhotoSpot.fromJson(Map<String, dynamic> j) => PhotoSpot(name: j['name'] as String? ?? 'Photo spot', latitude: (j['latitude'] as num).toDouble(), longitude: (j['longitude'] as num).toDouble(), type: j['type'] as String? ?? 'viewpoint', address: j['address'] as String?, description: j['description'] as String?);
}

class PhotoSpotService {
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
    throw Exception('Photo spot search temporarily unavailable: $last');
  }

  Future<List<PhotoSpot>> findNearby({required double latitude, required double longitude, int radiusMeters = 3000}) async {
    // Only explicitly mapped viewpoints. Ordinary parks and towers are not automatically photo spots.
    final q = '[out:json][timeout:25];(nwr["tourism"="viewpoint"]["name"](around:$radiusMeters,$latitude,$longitude););out center tags;';
    final response = await _request(q);
    final decoded = jsonDecode(response.body);
    if (decoded is! Map || decoded['elements'] is! List) throw const FormatException('Invalid photo spot response.');
    final unique = <String, PhotoSpot>{};
    for (final raw in decoded['elements'] as List) {
      if (raw is! Map) continue;
      final item = raw.cast<String, dynamic>();
      final tags = item['tags'] is Map ? (item['tags'] as Map).cast<String, dynamic>() : <String, dynamic>{};
      final lat = item['lat'] ?? (item['center'] as Map?)?['lat'];
      final lon = item['lon'] ?? (item['center'] as Map?)?['lon'];
      final name = (tags['name'] ?? '').toString().trim();
      if (lat is! num || lon is! num || name.isEmpty) continue;
      final address = (tags['addr:full'] ?? [tags['addr:housenumber'], tags['addr:street'], tags['addr:city']].where((v) => v != null && v.toString().trim().isNotEmpty).join(' ')).toString();
      final p = PhotoSpot(name: name, latitude: lat.toDouble(), longitude: lon.toDouble(), type: 'viewpoint', address: address.isEmpty ? null : address, description: tags['description']?.toString());
      unique.putIfAbsent('${name.toLowerCase()}|${lat.toStringAsFixed(5)}|${lon.toStringAsFixed(5)}', () => p);
    }
    return unique.values.toList();
  }

  String suggestedPhotoTime({required String spotType}) => 'Check weather and access; morning or late afternoon often gives softer light.';
}
