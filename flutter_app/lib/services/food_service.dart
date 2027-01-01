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
  factory FoodPlace.fromJson(Map<String, dynamic> json) => FoodPlace(name: json['name'] as String? ?? 'Food place', latitude: (json['latitude'] as num).toDouble(), longitude: (json['longitude'] as num).toDouble(), category: json['category'] as String? ?? 'food', cuisine: json['cuisine'] as String?, address: json['address'] as String?, openingHours: json['openingHours'] as String?);
}

/// Named restaurants, cafes, fast-food outlets, bakeries and food courts.
class FoodService {
  static const _endpoints = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
  ];

  Future<http.Response> _request(String query) async {
    Object? last;
    for (final endpoint in _endpoints) {
      try {
        final response = await http.post(Uri.parse(endpoint), headers: const {
            'Accept': 'application/json',
            'User-Agent': 'KarthikNYCTour/1.2 (nearby discovery)',
          }, body: {'data': query}).timeout(const Duration(seconds: 35));
        if (response.statusCode == 200) return response;
        last = 'HTTP ${response.statusCode}';
        if (response.statusCode == 429 || response.statusCode == 503) {
          final retryAfter = int.tryParse(response.headers['retry-after'] ?? '') ?? 10;
          await Future.delayed(Duration(seconds: retryAfter.clamp(10, 20).toInt()));
        }
      } catch (e) { last = e; }
    }
    throw Exception('Food search temporarily unavailable: $last');
  }

  Future<List<FoodPlace>> findNearby({required double latitude, required double longitude, int radiusMeters = 2000}) async {
    final query = '[out:json][timeout:25];(nwr["amenity"~"^(restaurant|cafe|fast_food|food_court)\$"]["name"](around:$radiusMeters,$latitude,$longitude);nwr["shop"="bakery"]["name"](around:$radiusMeters,$latitude,$longitude););out center tags;';
    final response = await _request(query);
    final decoded = jsonDecode(response.body);
    if (decoded is! Map || decoded['elements'] is! List) throw const FormatException('Invalid food search response.');
    final unique = <String, FoodPlace>{};
    for (final raw in decoded['elements'] as List) {
      if (raw is! Map) continue;
      final item = raw.cast<String, dynamic>();
      final tags = item['tags'] is Map ? (item['tags'] as Map).cast<String, dynamic>() : <String, dynamic>{};
      final lat = item['lat'] ?? (item['center'] as Map?)?['lat'];
      final lon = item['lon'] ?? (item['center'] as Map?)?['lon'];
      final name = (tags['name'] ?? '').toString().trim();
      if (lat is! num || lon is! num || name.isEmpty) continue;
      final category = (tags['amenity'] ?? tags['shop'] ?? 'food').toString();
      final address = (tags['addr:full'] ?? [tags['addr:housenumber'], tags['addr:street'], tags['addr:city']].where((v) => v != null && v.toString().trim().isNotEmpty).join(' ')).toString();
      final place = FoodPlace(name: name, latitude: lat.toDouble(), longitude: lon.toDouble(), category: category, cuisine: tags['cuisine']?.toString(), address: address.isEmpty ? null : address, openingHours: tags['opening_hours']?.toString());
      unique.putIfAbsent('${name.toLowerCase()}|${lat.toStringAsFixed(5)}|${lon.toStringAsFixed(5)}', () => place);
    }
    return unique.values.toList();
  }
}
