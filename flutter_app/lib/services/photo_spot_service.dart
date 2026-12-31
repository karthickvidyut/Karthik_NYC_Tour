import 'dart:convert';
import 'package:http/http.dart' as http;

class PhotoSpot {
  final String name;
  final double latitude;
  final double longitude;
  final String type;
  final String? description;
  const PhotoSpot({required this.name, required this.latitude, required this.longitude, required this.type, this.description});
}

/// Finds mapped viewpoints and photo-friendly places using free OSM data.
class PhotoSpotService {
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

  Future<List<PhotoSpot>> findNearby({required double latitude, required double longitude, int radiusMeters = 3000}) async {
    final query = '[out:json][timeout:25];'
        '(node["tourism"="viewpoint"](around:$radiusMeters,$latitude,$longitude);'
        'way["tourism"="viewpoint"](around:$radiusMeters,$latitude,$longitude);'
        'relation["tourism"="viewpoint"](around:$radiusMeters,$latitude,$longitude););'
        'out center tags;';
    final response = await _request(query);
    if (response.statusCode != 200) throw Exception('Photo spot search failed (${response.statusCode}).');
    final elements = (jsonDecode(response.body)['elements'] as List? ?? const []);
    final unique = <String, PhotoSpot>{};
    for (final raw in elements) {
      final item = raw as Map<String, dynamic>;
      final tags = (item['tags'] as Map?)?.cast<String, dynamic>() ?? {};
      final lat = item['lat'] ?? (item['center'] as Map?)?['lat'];
      final lon = item['lon'] ?? (item['center'] as Map?)?['lon'];
      if (lat is! num || lon is! num) continue;
      final spot = PhotoSpot(name: (tags['name'] ?? tags['description'] ?? 'Scenic photo spot').toString(), latitude: lat.toDouble(), longitude: lon.toDouble(), type: (tags['tourism'] ?? tags['leisure'] ?? tags['man_made'] ?? 'scenic place').toString(), description: tags['description']?.toString());
      final key = '${spot.name.toLowerCase()}|${spot.latitude.toStringAsFixed(5)}|${spot.longitude.toStringAsFixed(5)}';
      unique.putIfAbsent(key, () => spot);
    }
    return unique.values.toList();
  }

  /// General daylight guidance only; not a live sun-position calculation.
  String suggestedPhotoTime({required String spotType}) {
    final type = spotType.toLowerCase();
    if (type.contains('viewpoint') || type.contains('tower')) return 'Try sunrise or the hour before sunset; check local opening hours.';
    if (type.contains('park')) return 'Morning or late afternoon usually gives softer light.';
    return 'Morning or late afternoon is a good starting point; confirm access and weather.';
  }
}
