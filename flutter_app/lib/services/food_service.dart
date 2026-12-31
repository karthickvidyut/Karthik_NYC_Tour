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
  Map<String, dynamic> toJson() => {'name': name, 'latitude': latitude, 'longitude': longitude, 'category': category, 'cuisine': cuisine, 'address': address, 'openingHours': openingHours};
  factory FoodPlace.fromJson(Map<String, dynamic> json) => FoodPlace(name: json['name'] as String, latitude: (json['latitude'] as num).toDouble(), longitude: (json['longitude'] as num).toDouble(), category: json['category'] as String, cuisine: json['cuisine'] as String?, address: json['address'] as String?, openingHours: json['openingHours'] as String?);
}

/// Nearby restaurants, cafes and fast-food places from OpenStreetMap.
class FoodService {
  static const _endpoints = <String>[
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];

  Future<http.Response> _request(String query) async {
    Object? lastError;
    for (final endpoint in _endpoints) {
      try {
        final response = await http
            .post(Uri.parse(endpoint), body: {'data': query})
            .timeout(const Duration(seconds: 35));
        if (response.statusCode == 200) return response;
        lastError = Exception('Overpass returned HTTP ${response.statusCode}');
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('OpenStreetMap search failed on both data servers: $lastError');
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
