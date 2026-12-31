import 'dart:convert';
import 'package:http/http.dart' as http;

/// Nearby public toilets from OpenStreetMap via Overpass API.
class RestroomPlace {
  final String name;
  final double latitude;
  final double longitude;
  final String? access;
  final String? fee;
  final String? openingHours;

  const RestroomPlace({required this.name, required this.latitude, required this.longitude, this.access, this.fee, this.openingHours});

  factory RestroomPlace.fromOverpass(Map<String, dynamic> item) {
    final tags = (item['tags'] as Map?)?.cast<String, dynamic>() ?? {};
    return RestroomPlace(
      name: (tags['name'] ?? tags['operator'] ?? 'Public restroom').toString(),
      latitude: (item['lat'] as num).toDouble(),
      longitude: (item['lon'] as num).toDouble(),
      access: tags['access']?.toString(), fee: tags['fee']?.toString(), openingHours: tags['opening_hours']?.toString(),
    );
  }
}

class RestroomService {
  static const _endpoints = <String>[
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
    'https://overpass.nchc.org.tw/api/interpreter',
  ];

  Future<http.Response> _request(String query) async {
    Object? lastError;
    for (final endpoint in _endpoints) {
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          final response = await http.post(
            Uri.parse(endpoint),
            headers: const {'Accept': 'application/json', 'User-Agent': 'KarthikNYCTour/1.2'},
            body: {'data': query},
          ).timeout(const Duration(seconds: 35));
          if (response.statusCode == 200) return response;
          lastError = Exception('Overpass HTTP ${response.statusCode}');
          if (response.statusCode == 429 || response.statusCode == 503) {
            final retry = int.tryParse(response.headers['retry-after'] ?? '');
            await Future.delayed(Duration(seconds: retry == null ? 8 : retry.clamp(1, 20).toInt()));
            continue;
          }
          break;
        } catch (e) {
          lastError = e;
          await Future.delayed(Duration(seconds: 2 * (attempt + 1)));
        }
      }
    }
    throw Exception('OpenStreetMap search temporarily unavailable: $lastError');
  }

  Future<List<RestroomPlace>> findNearby({required double latitude, required double longitude, int radiusMeters = 2000}) async {
    final query = '[out:json][timeout:25];'
        '(node["amenity"="toilets"]["access"!="private"]["access"!="no"](around:$radiusMeters,$latitude,$longitude);'
        'way["amenity"="toilets"]["access"!="private"]["access"!="no"](around:$radiusMeters,$latitude,$longitude);'
        'relation["amenity"="toilets"]["access"!="private"]["access"!="no"](around:$radiusMeters,$latitude,$longitude););'
        'out center tags;';
    final response = await _request(query);
    if (response.statusCode != 200) throw Exception('Restroom search failed (${response.statusCode}).');
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final elements = (data['elements'] as List? ?? const []);
    final unique = <String, RestroomPlace>{};
    for (final raw in elements) {
      final item = raw as Map<String, dynamic>;
      final lat = item['lat'] ?? (item['center'] as Map?)?['lat'];
      final lon = item['lon'] ?? (item['center'] as Map?)?['lon'];
      if (lat is num && lon is num) {
        final restroom = RestroomPlace.fromOverpass({...item, 'lat': lat, 'lon': lon});
        final key = '${restroom.name.toLowerCase()}|${restroom.latitude.toStringAsFixed(5)}|${restroom.longitude.toStringAsFixed(5)}';
        unique.putIfAbsent(key, () => restroom);
      }
    }
    return unique.values.toList();
  }
}
