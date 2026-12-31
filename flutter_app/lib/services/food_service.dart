import 'dart:convert';
import 'package:http/http.dart' as http;

class FoodPlace {
  final String name;
  final double latitude;
  final double longitude;
  final String category;
  final String? cuisine;
  final String? address;
  final String? openingHours;
  const FoodPlace({required this.name, required this.latitude, required this.longitude, required this.category, this.cuisine, this.address, this.openingHours});
}

/// Nearby restaurants, cafes and fast-food places from OpenStreetMap.
class FoodService {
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

  Future<List<FoodPlace>> findNearby({required double latitude, required double longitude, int radiusMeters = 2000}) async {
    final query = '[out:json][timeout:25];(node["amenity"~"^(restaurant|cafe|fast_food|food_court)\$"](around:$radiusMeters,$latitude,$longitude);way["amenity"~"^(restaurant|cafe|fast_food|food_court)\$"](around:$radiusMeters,$latitude,$longitude););out center tags;';
    final response = await _request(query);
    if (response.statusCode != 200) throw Exception('Food search failed (${response.statusCode}).');
    final elements = (jsonDecode(response.body)['elements'] as List? ?? const []);
    final results = <FoodPlace>[];
    for (final raw in elements) {
      final item = raw as Map<String, dynamic>;
      final tags = (item['tags'] as Map?)?.cast<String, dynamic>() ?? {};
      final lat = item['lat'] ?? (item['center'] as Map?)?['lat'];
      final lon = item['lon'] ?? (item['center'] as Map?)?['lon'];
      if (lat is! num || lon is! num) continue;
      final addressParts = [tags['addr:housenumber'], tags['addr:street'], tags['addr:city']].where((v) => v != null && v.toString().isNotEmpty).join(' ');
      results.add(FoodPlace(name: (tags['name'] ?? 'Food place').toString(), latitude: lat.toDouble(), longitude: lon.toDouble(), category: (tags['amenity'] ?? 'food').toString(), cuisine: tags['cuisine']?.toString(), address: addressParts.isEmpty ? null : addressParts, openingHours: tags['opening_hours']?.toString()));
    }
    return results;
  }
}
