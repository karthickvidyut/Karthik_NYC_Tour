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
  Map<String, dynamic> toJson() => {'name': name, 'latitude': latitude, 'longitude': longitude, 'access': access, 'fee': fee, 'openingHours': openingHours};
  factory RestroomPlace.fromJson(Map<String, dynamic> json) => RestroomPlace(name: json['name'] as String, latitude: (json['latitude'] as num).toDouble(), longitude: (json['longitude'] as num).toDouble(), access: json['access'] as String?, fee: json['fee'] as String?, openingHours: json['openingHours'] as String?);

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
  static const _endpoint = 'https://overpass-api.de/api/interpreter';

  Future<List<RestroomPlace>> findNearby({required double latitude, required double longitude, int radiusMeters = 2000}) async {
    final query = '[out:json][timeout:25];(node["amenity"="toilets"](around:$radiusMeters,$latitude,$longitude);way["amenity"="toilets"](around:$radiusMeters,$latitude,$longitude);relation["amenity"="toilets"](around:$radiusMeters,$latitude,$longitude););out center tags;';
    final response = await http.post(Uri.parse(_endpoint), body: {'data': query}).timeout(const Duration(seconds: 35));
    if (response.statusCode != 200) throw Exception('Restroom search failed (${response.statusCode}).');
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final elements = (data['elements'] as List? ?? const []);
    final results = <RestroomPlace>[];
    for (final raw in elements) {
      final item = raw as Map<String, dynamic>;
      final lat = item['lat'] ?? (item['center'] as Map?)?['lat'];
      final lon = item['lon'] ?? (item['center'] as Map?)?['lon'];
      if (lat is num && lon is num) {
        results.add(RestroomPlace.fromOverpass({...item, 'lat': lat, 'lon': lon}));
      }
    }
    return results;
  }
}
