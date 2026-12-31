import 'dart:convert';
import 'package:http/http.dart' as http;

class TransitStop {
  final String name;
  final double latitude;
  final double longitude;
  final String kind;
  final String? operatorName;
  const TransitStop({required this.name, required this.latitude, required this.longitude, required this.kind, this.operatorName});
  Map<String, dynamic> toJson() => {'name': name, 'latitude': latitude, 'longitude': longitude, 'kind': kind, 'operatorName': operatorName};
  factory TransitStop.fromJson(Map<String, dynamic> json) => TransitStop(name: json['name'] as String, latitude: (json['latitude'] as num).toDouble(), longitude: (json['longitude'] as num).toDouble(), kind: json['kind'] as String, operatorName: json['operatorName'] as String?);
}

/// Finds mapped transit stops. This is discovery information, not live arrivals.
class TransportService {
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

  Future<List<TransitStop>> findNearby({required double latitude, required double longitude, int radiusMeters = 1200}) async {
    final query = '[out:json][timeout:25];(node["railway"="station"](around:$radiusMeters,$latitude,$longitude);node["railway"="subway_entrance"](around:$radiusMeters,$latitude,$longitude);node["public_transport"="platform"](around:$radiusMeters,$latitude,$longitude);node["amenity"="ferry_terminal"](around:$radiusMeters,$latitude,$longitude););out body tags;';
    final response = await _request(query);
    if (response.statusCode != 200) throw Exception('Transit search failed (${response.statusCode}).');
    final elements = (jsonDecode(response.body)['elements'] as List? ?? const []);
    return elements.map((raw) {
      final item = raw as Map<String, dynamic>;
      final tags = (item['tags'] as Map?)?.cast<String, dynamic>() ?? {};
      final kind = (tags['railway'] ?? tags['public_transport'] ?? tags['amenity'] ?? 'transit stop').toString();
      return TransitStop(name: (tags['name'] ?? tags['ref'] ?? 'Transit stop').toString(), latitude: (item['lat'] as num).toDouble(), longitude: (item['lon'] as num).toDouble(), kind: kind, operatorName: tags['operator']?.toString());
    }).toList();
  }

  /// Official free information pages; fares and service can change.
  static const officialLinks = <String, String>{
    'NYC Subway and Bus': 'https://new.mta.info/',
    'PATH': 'https://www.panynj.gov/path/en/index.html',
    'NYC Ferry': 'https://www.ferry.nyc/',
    'NJ TRANSIT': 'https://www.njtransit.com/',
  };
}
