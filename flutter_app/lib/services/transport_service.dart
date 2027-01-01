import 'dart:convert';
import 'package:http/http.dart' as http;

class TransitStop {
  final String name;
  final double latitude;
  final double longitude;
  final String kind;
  final String? operatorName;
  final String? address;
  final String? routeRefs;
  const TransitStop({required this.name, required this.latitude, required this.longitude, required this.kind, this.operatorName, this.address, this.routeRefs});
  Map<String, dynamic> toJson() => {'name': name, 'latitude': latitude, 'longitude': longitude, 'kind': kind, 'operatorName': operatorName, 'address': address, 'routeRefs': routeRefs};
  factory TransitStop.fromJson(Map<String, dynamic> j) => TransitStop(name: j['name'] as String? ?? 'Transit stop', latitude: (j['latitude'] as num).toDouble(), longitude: (j['longitude'] as num).toDouble(), kind: j['kind'] as String? ?? 'transit stop', operatorName: j['operatorName'] as String?, address: j['address'] as String?, routeRefs: j['routeRefs'] as String?);
}

class TransportService {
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
    throw Exception('Transit search temporarily unavailable: $last');
  }

  Future<List<TransitStop>> findNearby({required double latitude, required double longitude, int radiusMeters = 1200}) async {
    final q = '[out:json][timeout:25];(nwr["railway"~"^(station|halt|tram_stop)\$"]["name"](around:$radiusMeters,$latitude,$longitude);nwr["highway"="bus_stop"]["name"](around:$radiusMeters,$latitude,$longitude);nwr["public_transport"="platform"]["name"]["bus"="yes"](around:$radiusMeters,$latitude,$longitude);nwr["public_transport"="platform"]["name"]["train"="yes"](around:$radiusMeters,$latitude,$longitude);nwr["railway"="platform"]["name"](around:$radiusMeters,$latitude,$longitude););out center tags;';
    final response = await _request(q);
    final decoded = jsonDecode(response.body);
    if (decoded is! Map || decoded['elements'] is! List) throw const FormatException('Invalid transit search response.');
    final unique = <String, TransitStop>{};
    final numericOnly = RegExp(r'^[0-9;:,/ -]+$');
    for (final raw in decoded['elements'] as List) {
      if (raw is! Map) continue;
      final item = raw.cast<String, dynamic>();
      final tags = item['tags'] is Map ? (item['tags'] as Map).cast<String, dynamic>() : <String, dynamic>{};
      final lat = item['lat'] ?? (item['center'] as Map?)?['lat'];
      final lon = item['lon'] ?? (item['center'] as Map?)?['lon'];
      final name = (tags['name'] ?? '').toString().trim();
      if (lat is! num || lon is! num || name.isEmpty || numericOnly.hasMatch(name)) continue;
      final isBus = tags['highway'] == 'bus_stop' || tags['bus'] == 'yes';
      final isRail = tags['railway'] == 'station' || tags['railway'] == 'halt' || tags['railway'] == 'tram_stop' || tags['railway'] == 'platform' || tags['train'] == 'yes' || tags['public_transport'] == 'station';
      if (!isBus && !isRail) continue;
      final address = (tags['addr:full'] ?? [tags['addr:housenumber'], tags['addr:street'], tags['addr:city']].where((v) => v != null && v.toString().trim().isNotEmpty).join(' ')).toString();
      final kind = isBus ? 'Bus stop' : (tags['railway'] == 'tram_stop' ? 'Tram stop' : 'Train / subway station');
      final p = TransitStop(name: name, latitude: lat.toDouble(), longitude: lon.toDouble(), kind: kind, operatorName: tags['operator']?.toString(), address: address.isEmpty ? null : address, routeRefs: tags['route_ref']?.toString() ?? tags['ref']?.toString());
      unique.putIfAbsent('${name.toLowerCase()}|${lat.toStringAsFixed(5)}|${lon.toStringAsFixed(5)}', () => p);
    }
    return unique.values.toList();
  }

  static const officialLinks = <String, String>{
    'NYC Subway and Bus (MTA)': 'https://new.mta.info/',
    'PATH': 'https://www.panynj.gov/path/en/index.html',
    'NJ TRANSIT': 'https://www.njtransit.com/',
  };
}
