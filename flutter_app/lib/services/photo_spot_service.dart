import 'dart:convert';
import 'package:http/http.dart' as http;

class PhotoSpot {
  final String name;
  final double latitude;
  final double longitude;
  final String type;
  final String? description;
  const PhotoSpot({required this.name, required this.latitude, required this.longitude, required this.type, this.description});
  Map<String, dynamic> toJson() => {'name': name, 'latitude': latitude, 'longitude': longitude, 'type': type, 'description': description};
  factory PhotoSpot.fromJson(Map<String, dynamic> json) => PhotoSpot(name: json['name'] as String, latitude: (json['latitude'] as num).toDouble(), longitude: (json['longitude'] as num).toDouble(), type: json['type'] as String, description: json['description'] as String?);
}

/// Finds mapped viewpoints and photo-friendly places using free OSM data.
class PhotoSpotService {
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

  Future<List<PhotoSpot>> findNearby({required double latitude, required double longitude, int radiusMeters = 3000}) async {
    final query = '[out:json][timeout:25];(node["tourism"="viewpoint"](around:$radiusMeters,$latitude,$longitude);way["tourism"="viewpoint"](around:$radiusMeters,$latitude,$longitude);node["leisure"="park"](around:$radiusMeters,$latitude,$longitude);node["man_made"="tower"](around:$radiusMeters,$latitude,$longitude););out center tags;';
    final response = await _request(query);
    if (response.statusCode != 200) throw Exception('Photo spot search failed (${response.statusCode}).');
    final elements = (jsonDecode(response.body)['elements'] as List? ?? const []);
    final results = <PhotoSpot>[];
    for (final raw in elements) {
      final item = raw as Map<String, dynamic>;
      final tags = (item['tags'] as Map?)?.cast<String, dynamic>() ?? {};
      final lat = item['lat'] ?? (item['center'] as Map?)?['lat'];
      final lon = item['lon'] ?? (item['center'] as Map?)?['lon'];
      if (lat is! num || lon is! num) continue;
      results.add(PhotoSpot(name: (tags['name'] ?? tags['description'] ?? 'Scenic photo spot').toString(), latitude: lat.toDouble(), longitude: lon.toDouble(), type: (tags['tourism'] ?? tags['leisure'] ?? tags['man_made'] ?? 'scenic place').toString(), description: tags['description']?.toString()));
    }
    return results;
  }

  /// General daylight guidance only; not a live sun-position calculation.
  String suggestedPhotoTime({required String spotType}) {
    final type = spotType.toLowerCase();
    if (type.contains('viewpoint') || type.contains('tower')) return 'Try sunrise or the hour before sunset; check local opening hours.';
    if (type.contains('park')) return 'Morning or late afternoon usually gives softer light.';
    return 'Morning or late afternoon is a good starting point; confirm access and weather.';
  }
}
