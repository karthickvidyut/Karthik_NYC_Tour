import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:url_launcher/url_launcher.dart';

import 'main.dart';

const Color _navy = Color(0xFF10233F);
const Color _blue = Color(0xFF2563EB);
const Color _ink = Color(0xFF17263C);
const Color _muted = Color(0xFF64748B);
const Color _green = Color(0xFF16A34A);
const Color _orange = Color(0xFFEA580C);
const Color _yellow = Color(0xFFEAB308);
const Color _grey = Color(0xFF64748B);
const String _tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const String _valhallaUrl = 'https://valhalla1.openstreetmap.de/route';

double milesBetween(Place a, Place b) {
  const radiusMiles = 3958.8;
  final lat1 = a.lat * math.pi / 180;
  final lat2 = b.lat * math.pi / 180;
  final dLat = (b.lat - a.lat) * math.pi / 180;
  final dLng = (b.lng - a.lng) * math.pi / 180;
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(lat1) *
          math.cos(lat2) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * radiusMiles * math.asin(math.sqrt(h));
}

bool isFood(Place place) =>
    place.category.toLowerCase().contains('food') ||
    place.category.toLowerCase().contains('market') ||
    place.category.toLowerCase().contains('restaurant') ||
    <String>{
      'Chelsea Market',
      'Chinatown',
      'Little Italy',
      'Stone Street',
      'Union Square',
    }.contains(place.name);

// Small category symbols used consistently in the discovery list and map.
String _foodKind(Place place) {
  final value = '${place.name} ${place.category} ${place.description}'.toLowerCase();
  if (RegExp(r'\bpizza\b|pizzeria').hasMatch(value)) return 'pizza';
  if (RegExp(r'\btaco\b|taqueria|mexican').hasMatch(value)) return 'taco';
  if (RegExp(r'\bchai\b|tea shop|tea house|bubble tea').hasMatch(value)) {
    return 'chai';
  }
  return 'food';
}

IconData placeSymbol(Place place) {
  if (isFood(place)) {
    switch (_foodKind(place)) {
      case 'pizza':
        return Icons.local_pizza_rounded;
      case 'taco':
        return Icons.lunch_dining_rounded;
      case 'chai':
        return Icons.emoji_food_beverage_rounded;
      default:
        return Icons.restaurant_rounded;
    }
  }
  final value = place.category.toLowerCase();
  if (value.contains('street')) return Icons.signpost_rounded;
  if (value.contains('museum') || value.contains('gallery')) return Icons.museum_rounded;
  if (value.contains('park') || value.contains('garden')) return Icons.park_rounded;
  if (value.contains('view') || value.contains('observation') || value.contains('tower')) {
    return Icons.visibility_rounded;
  }
  if (value.contains('church') || value.contains('religious')) return Icons.church_rounded;
  if (value.contains('transport') || value.contains('station')) return Icons.train_rounded;
  if (value.contains('shopping') || value.contains('store')) return Icons.shopping_bag_rounded;
  return Icons.place_rounded;
}

Color placeSymbolColor(Place place) {
  if (isFood(place)) {
    switch (_foodKind(place)) {
      case 'pizza':
        return const Color(0xFFEA580C);
      case 'taco':
        return const Color(0xFFB7791F);
      case 'chai':
        return const Color(0xFF8B5E3C);
      default:
        return const Color(0xFFDB6B32);
    }
  }
  if (place.category.toLowerCase().contains('street')) {
    return const Color(0xFF7C3AED);
  }
  return _blue;
}

enum AdmissionKind { free, ticket, conditional }

class AdmissionInfo {
  final AdmissionKind kind;
  final String label;
  final String note;
  const AdmissionInfo(this.kind, this.label, this.note);
}

AdmissionInfo admissionInfo(Place place) {
  final name = place.name.toLowerCase();
  final category = place.category.toLowerCase();
  const ticketPlaces = {
    'statue of liberty', 'ellis island museum', 'empire state building',
    'top of the rock', 'one world observatory', 'summit one vanderbilt',
    'edge at hudson yards', 'metropolitan museum of art',
    'american museum of natural history', 'museum of modern art',
    'intrepid museum', 'solomon r. guggenheim museum',
    'brooklyn museum', 'brooklyn botanic garden', 'prospect park zoo',
    'queens museum',
    'bronx zoo', 'central park zoo', 'queens zoo', 'staten island zoo',
    'new york aquarium', 'new york botanical garden', 'wave hill',
    'the cloisters', 'noguchi museum', 'museum of the moving image',
    'louis armstrong house museum', 'morris-jumel mansion',
    'jane\'s carousel', 'snug harbor cultural center & botanical garden',
    'chinese scholar\'s garden',
  };
  const conditionalPlaces = {
    '9/11 memorial & museum': 'The outdoor memorial is free; the museum requires a ticket.',
    'queens botanical garden': 'Grounds access and special exhibits may have different fees; check current admission.',
    'governors island': 'Island access is free; ferry fare may apply depending on operator and sailing.',
    'green-wood cemetery': 'Self-guided grounds access is generally free; tours and programs may be paid.',
    'hamilton grange national memorial': 'Free admission; timed entry or tour availability may apply.',
    'african burial ground national monument': 'Free admission; check visitor-center hours.',
    'old stone house': 'Admission may be donation-based or vary by exhibition and opening day.',
    'city hall park': 'Park is free; City Hall tours require advance reservation.',
    'pier 17 rooftop': 'Public access can vary by event; some events require tickets.',
    'coney island boardwalk': 'Boardwalk and beach are free; amusement rides and attractions are paid.',
    'rockaway beach': 'Beach access is free; seasonal facilities and activities may cost extra.',
    'the high line': 'Free public access; some special programs are ticketed.',
    'little island': 'General park access is free; special events may be ticketed.',
    'snug harbor cultural center & botanical garden': 'Grounds are generally free; some gardens, museums and events require tickets.',
    'four freedoms park': 'Park admission is free; check seasonal opening and access notices.',
    'roosevelt island': 'Waterfront access is free; the tram/subway requires transit fare.',
    'the battery': 'Park access is free; ferry tickets are separate.',
    'fraunces tavern': 'The museum requires a ticket; the restaurant and bar do not require a museum ticket.',
    'brooklyn museum': 'General admission applies; special pricing and free/discounted eligibility may apply to some visitors.',
    'queens museum': 'Admission is pay-what-you-wish/suggested contribution; check current exhibitions and policies.',
  };
  if (conditionalPlaces.containsKey(name)) {
    return AdmissionInfo(
      AdmissionKind.conditional,
      'FREE / CHECK',
      conditionalPlaces[name]!,
    );
  }
  if (ticketPlaces.contains(name) ||
      category.contains('observation deck') ||
      category.contains('zoo') ||
      category.contains('aquarium')) {
    var note = 'Paid admission is normally required. Check the official venue site for current prices, dates and discounts.';
    if (name == 'metropolitan museum of art') {
      note = 'General admission is paid. New York State residents and NY/NJ/CT students may qualify for pay-what-you-wish admission; eligibility rules apply.';
    } else if (name == 'bronx zoo') {
      note = 'Date-specific admission ticket is normally required. Free Wednesday admission may be available with an advance reservation.';
    } else if (name == 'central park zoo' || name == 'new york aquarium') {
      note = 'Date-specific tickets are normally required. Check the official ticket page for free-day reservations and current prices.';
    } else if (name == 'new york botanical garden') {
      note = 'A ticket is normally required. Some free/discounted grounds-access periods apply; eligibility and hours vary.';
    }
    return AdmissionInfo(AdmissionKind.ticket, 'TICKET REQUIRED', note);
  }
  if (category.contains('museum') || category.contains('garden') || category.contains('historic site')) {
    return const AdmissionInfo(AdmissionKind.conditional, 'CHECK ADMISSION', 'Admission rules vary by venue, exhibition, tour or visitor eligibility. Check the official venue site before visiting.');
  }
  return const AdmissionInfo(AdmissionKind.free, 'FREE ACCESS', 'Public outdoor access is generally free. Food, transport, tours, rentals and special events may cost extra.');
}

String? officialAdmissionUrl(Place place) {
  switch (place.name.toLowerCase()) {
    case 'empire state building': return 'https://www.esbnyc.com/';
    case 'metropolitan museum of art': return 'https://www.metmuseum.org/plan-your-visit';
    case 'museum of modern art': return 'https://www.moma.org/visit/';
    case 'solomon r. guggenheim museum': return 'https://www.guggenheim.org/plan-your-visit';
    case 'bronx zoo': return 'https://bronxzoo.com/plan-your-visit/hours-and-rates';
    case 'central park zoo': return 'https://centralparkzoo.com/shop/ticket-options';
    case 'new york aquarium': return 'https://nyaquarium.com/shop/ticket-options';
    case 'new york botanical garden': return 'https://www.nybg.org/visit/admission';
    case '9/11 memorial & museum': return 'https://www.911memorial.org/visit/museum';
    default: return null;
  }
}

Widget admissionBadge(Place place) {
  final info = admissionInfo(place);
  final color = switch (info.kind) {
    AdmissionKind.free => _green,
    AdmissionKind.ticket => _orange,
    AdmissionKind.conditional => const Color(0xFF9A6700),
  };
  final url = officialAdmissionUrl(place);
  return Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 8,
    children: [
      Tooltip(
        message: info.note,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: color.withOpacity(.10),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(info.label, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w900)),
        ),
      ),
      if (url != null)
        InkWell(
          onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 3),
            child: Text('Official tickets / info', style: TextStyle(color: _blue, fontSize: 9, fontWeight: FontWeight.w800, decoration: TextDecoration.underline)),
          ),
        ),
    ],
  );
}

int _estimatedMinutes(double miles) =>
    math.max(1, (miles / 3 * 60).round()).toInt();

Future<void> _openOsmDirections(Place source, Place destination) async {
  final uri = Uri.parse(
    'https://www.openstreetmap.org/directions?engine=fossgis_osrm_foot'
    '&route=${source.lat}%2C${source.lng}%3B${destination.lat}%2C${destination.lng}',
  );
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

class WalkingStep {
  final String instruction;
  final String street;
  final double miles;
  final int minutes;
  final int maneuverType;

  const WalkingStep({
    required this.instruction,
    required this.street,
    required this.miles,
    required this.minutes,
    required this.maneuverType,
  });

  IconData get icon {
    switch (maneuverType) {
      case 1:
      case 2:
      case 3:
        return Icons.directions_walk_rounded;
      case 4:
      case 5:
      case 6:
        return Icons.flag_rounded;
      case 9:
      case 10:
      case 11:
      case 17:
      case 19:
      case 22:
        return Icons.turn_right_rounded;
      case 12:
        return Icons.u_turn_right_rounded;
      case 13:
      case 14:
      case 15:
      case 16:
      case 18:
      case 20:
      case 23:
        return Icons.turn_left_rounded;
      default:
        return Icons.straight_rounded;
    }
  }
}

class WalkingRoute {
  final List<LatLng> points;
  final double miles;
  final int minutes;
  final List<WalkingStep> steps;

  const WalkingRoute({
    required this.points,
    required this.miles,
    required this.minutes,
    this.steps = const [],
  });
}

String _fallbackManeuverInstruction(int type, String street) {
  final road = street.isEmpty ? 'the route' : street;
  switch (type) {
    case 1:
    case 2:
    case 3:
      return 'Start walking on $road';
    case 4:
    case 5:
    case 6:
      return 'Arrive at your destination';
    case 9:
      return 'Bear slightly right onto $road';
    case 10:
    case 17:
    case 19:
    case 22:
      return 'Turn right onto $road';
    case 11:
      return 'Turn sharply right onto $road';
    case 12:
      return 'Make a U-turn';
    case 13:
      return 'Turn sharply left onto $road';
    case 14:
    case 16:
    case 18:
    case 20:
    case 23:
      return 'Turn left onto $road';
    case 15:
      return 'Bear slightly left onto $road';
    case 24:
      return 'Merge onto $road';
    case 25:
    case 26:
      return 'Continue through the roundabout';
    default:
      return 'Continue along $road';
  }
}

List<WalkingStep> _parseWalkingSteps(List<dynamic>? rawSteps) {
  if (rawSteps == null) return const [];
  final steps = <WalkingStep>[];
  for (final raw in rawSteps) {
    if (raw is! Map<String, dynamic>) continue;
    final streetNames = (raw['street_names'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .where((name) => name.trim().isNotEmpty)
        .toList();
    final street = streetNames.join(' / ');
    final type = (raw['type'] as num?)?.toInt() ?? 8;
    final length = (raw['length'] as num?)?.toDouble() ?? 0;
    final seconds = (raw['time'] as num?)?.toDouble() ?? 0;
    var instruction = (raw['instruction'] as String? ?? '').trim();
    if (instruction.isEmpty || instruction.toLowerCase().contains('unnamed road')) {
      instruction = _fallbackManeuverInstruction(type, street);
    }
    steps.add(WalkingStep(
      instruction: instruction,
      street: street,
      miles: length,
      minutes: (seconds / 60).round(),
      maneuverType: type,
    ));
  }
  return steps;
}

Future<WalkingRoute> fetchWalkingRoute(Place source, Place destination) async {
  Object? firstError;
  try {
    final response = await http.post(
      Uri.parse(_valhallaUrl),
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'User-Agent': 'KarthikNYCTour/1.1 (walking directions)',
      },
      body: jsonEncode({
        'locations': [
          {'lat': source.lat, 'lon': source.lng},
          {'lat': destination.lat, 'lon': destination.lng},
        ],
        'costing': 'pedestrian',
        'units': 'miles',
        'shape_format': 'polyline6',
      }),
    ).timeout(const Duration(seconds: 18));
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final trip = data['trip'] as Map<String, dynamic>?;
      final legs = trip?['legs'] as List<dynamic>?;
      if (legs != null && legs.isNotEmpty) {
        final leg = legs.first as Map<String, dynamic>;
        final shape = leg['shape'] as String?;
        if (shape != null && shape.isNotEmpty) {
          final summary = leg['summary'] as Map<String, dynamic>? ?? {};
          final length = (summary['length'] as num?)?.toDouble() ?? 0;
          final seconds = (summary['time'] as num?)?.toDouble() ?? 0;
          return WalkingRoute(
            points: _decodePolyline6(shape),
            miles: length,
            minutes: math.max(1, (seconds / 60).round()).toInt(),
            steps: _parseWalkingSteps(leg['maneuvers'] as List<dynamic>?),
          );
        }
      }
      firstError = Exception('The primary routing service returned no usable route.');
    } else {
      firstError = Exception('Primary routing service returned ${response.statusCode}.');
    }
  } catch (error) {
    firstError = error;
  }

  // Independent public pedestrian-routing fallback (OSM routing.openstreetmap.de).
  try {
    final coordinates = '${source.lng},${source.lat};${destination.lng},${destination.lat}';
    final uri = Uri.parse('https://routing.openstreetmap.de/routed-foot/route/v1/driving/$coordinates')
        .replace(queryParameters: {
          'overview': 'full',
          'steps': 'true',
          'geometries': 'polyline6',
          'alternatives': 'false',
        });
    final response = await http.get(uri, headers: const {
      'Accept': 'application/json',
      'User-Agent': 'KarthikNYCTour/1.1 (walking directions)',
    }).timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) {
      throw Exception('Backup walking service returned ${response.statusCode}.');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final routes = data['routes'] as List<dynamic>?;
    if (routes == null || routes.isEmpty) throw Exception('No pedestrian route found.');
    final route = routes.first as Map<String, dynamic>;
    final geometry = route['geometry'] as String?;
    if (geometry == null || geometry.isEmpty) throw Exception('No route geometry returned.');
    final legs = route['legs'] as List<dynamic>? ?? const [];
    final steps = <WalkingStep>[];
    for (final rawLeg in legs) {
      final leg = rawLeg as Map<String, dynamic>;
      for (final rawStep in (leg['steps'] as List<dynamic>? ?? const [])) {
        final step = rawStep as Map<String, dynamic>;
        final name = (step['name'] as String? ?? '').trim();
        final maneuver = step['maneuver'] as Map<String, dynamic>? ?? {};
        final type = maneuver['type'] as String? ?? '';
        final modifier = maneuver['modifier'] as String? ?? '';
        String instruction;
        if (type == 'arrive') {
          instruction = 'Arrive at your destination';
        } else if (type == 'depart') {
          instruction = 'Start walking${name.isEmpty ? '' : ' on $name'}';
        } else if (type == 'turn' || type == 'end of road' || type == 'fork') {
          instruction = 'Turn ${modifier.isEmpty ? 'ahead' : modifier}${name.isEmpty ? '' : ' onto $name'}';
        } else if (type == 'roundabout' || type == 'rotary') {
          instruction = 'Continue through the roundabout${name.isEmpty ? '' : ' onto $name'}';
        } else {
          instruction = 'Continue${name.isEmpty ? ' along the walking path' : ' along $name'}';
        }
        final meters = (step['distance'] as num?)?.toDouble() ?? 0;
        final seconds = (step['duration'] as num?)?.toDouble() ?? 0;
        final turnIconType = modifier.contains('left') ? 14 : modifier.contains('right') ? 10 : 8;
        steps.add(WalkingStep(
          instruction: instruction,
          street: name,
          miles: meters / 1609.344,
          minutes: (seconds / 60).round(),
          maneuverType: turnIconType,
        ));
      }
    }
    final meters = (route['distance'] as num?)?.toDouble() ?? 0;
    final seconds = (route['duration'] as num?)?.toDouble() ?? 0;
    return WalkingRoute(
      points: _decodePolyline6(geometry),
      miles: meters / 1609.344,
      minutes: math.max(1, (seconds / 60).round()).toInt(),
      steps: steps,
    );
  } catch (backupError) {
    throw Exception('Walking route could not be loaded from either public routing service. Primary: $firstError Backup: $backupError');
  }
}

List<LatLng> _decodePolyline6(String encoded) {
  final coordinates = <LatLng>[];
  var index = 0;
  var latitude = 0;
  var longitude = 0;

  while (index < encoded.length) {
    var result = 0;
    var shift = 0;
    int byte;
    do {
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20 && index < encoded.length);
    final deltaLat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
    latitude += deltaLat;

    result = 0;
    shift = 0;
    do {
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20 && index < encoded.length);
    final deltaLng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
    longitude += deltaLng;

    coordinates.add(LatLng(latitude / 1000000, longitude / 1000000));
  }
  return coordinates;
}

class NycLogo extends StatelessWidget {
  final double size;
  const NycLogo({super.key, this.size = 54});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * .30),
          gradient: const LinearGradient(
            colors: [Color(0xFF5B6CFF), Color(0xFF172B55), Color(0xFF101B36)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: const Color(0xFF9FB5FF), width: 1.2),
          boxShadow: const [
            BoxShadow(color: Color(0x332D4ED8), blurRadius: 15, offset: Offset(0, 6)),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(Icons.apartment_rounded, color: Colors.white, size: size * .55),
            Positioned(
              right: size * .04,
              top: size * .03,
              child: Icon(Icons.auto_awesome_rounded, color: const Color(0xFFFFD166), size: size * .30),
            ),
            Positioned(
              left: size * .08,
              bottom: size * .04,
              child: Icon(Icons.location_on_rounded, color: const Color(0xFF67E8F9), size: size * .30),
            ),
          ],
        ),
      );
}

class AstraNycMark extends StatelessWidget {
  final double size;
  const AstraNycMark({super.key, this.size = 34});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFF7C3AED), Color(0xFF2563EB), Color(0xFF0F766E)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: const [BoxShadow(color: Color(0x332563EB), blurRadius: 10, offset: Offset(0, 4))],
        ),
        child: Icon(Icons.auto_awesome_rounded, color: Colors.white, size: size * .58),
      );
}

class HomeDashboard extends StatelessWidget {
  final List<Place> places;
  final Place startPlace;
  final int savedCount;
  final int visitedCount;
  final ValueChanged<int> onTab;
  final ValueChanged<Place> onSelectPlace;

  const HomeDashboard({
    super.key,
    required this.places,
    required this.startPlace,
    required this.savedCount,
    required this.visitedCount,
    required this.onTab,
    required this.onSelectPlace,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFEAF0F8),
        body: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                  child: Row(
                    children: [
                      const NycLogo(),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Karthik NYC Tour',
                              style: TextStyle(
                                color: _navy,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'Your personal New York walking companion',
                              style: TextStyle(color: _muted, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Open AI travel assistant',
                        onPressed: () => onTab(3),
                        icon: const AstraNycMark(size: 34),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 2, 16, 17),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      colors: [_navy, Color(0xFF1E4F91)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'EXPLORE NEW YORK CITY',
                        style: TextStyle(
                          color: Color(0xFFFFD166),
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                          fontSize: 11,
                        ),
                      ),
                      SizedBox(height: 9),
                      Text(
                        'Plan. Discover. Walk.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 7),
                      Text(
                        'Discover attractions within 2 miles and build a connected walking tour.',
                        style: TextStyle(
                          color: Color(0xFFD9E7FF),
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: NycWeatherCard(place: startPlace),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: 11,
                  crossAxisSpacing: 11,
                  childAspectRatio: 1.48,
                  children: [
                    _HomeTile(
                      icon: Icons.radar,
                      title: 'Nearby attractions',
                      subtitle: 'Within 2 miles',
                      tint: const Color(0xFFE5F0FF),
                      onTap: () => onTab(1),
                    ),
                    _HomeTile(
                      icon: Icons.route,
                      title: 'Walking itinerary',
                      subtitle: 'Street-level routes',
                      tint: const Color(0xFFE9EDFF),
                      onTap: () => onTab(2),
                    ),
                    _HomeTile(
                      icon: Icons.restaurant,
                      title: 'Food discovery',
                      subtitle: 'Nearby food stops',
                      tint: const Color(0xFFFFEEE3),
                      onTap: () => onTab(5),
                    ),
                    _HomeTile(
                      icon: Icons.auto_awesome_rounded,
                      title: 'AI travel assistant',
                      subtitle: 'Ask about NYC',
                      tint: const Color(0xFFE4F5F0),
                      onTap: () => onTab(3),
                    ),
                    _HomeTile(
                      icon: Icons.map_outlined,
                      title: 'NYC places',
                      subtitle: '${places.length} places stored',
                      tint: const Color(0xFFEAF1F8),
                      onTap: () => onTab(1),
                    ),
                    _HomeTile(
                      icon: Icons.bookmark_outline,
                      title: 'Saved & visited',
                      subtitle: '$savedCount saved · $visitedCount visited',
                      tint: const Color(0xFFFFF4D9),
                      onTap: () => onTab(4),
                    ),
                    _HomeTile(
                      icon: Icons.camera_alt_outlined,
                      title: 'Photo spots',
                      subtitle: 'Scenic locations & light tips',
                      tint: const Color(0xFFECEBFF),
                      onTap: () => onTab(5),
                    ),
                    _HomeTile(
                      icon: Icons.wc_rounded,
                      title: 'Public restrooms',
                      subtitle: 'Nearby mapped facilities',
                      tint: const Color(0xFFE4F5F0),
                      onTap: () => onTab(5),
                    ),
                    _HomeTile(
                      icon: Icons.train_rounded,
                      title: 'Public transport',
                      subtitle: 'Nearby stations & official links',
                      tint: const Color(0xFFFFEEEE),
                      onTap: () => onTab(5),
                    ),
                  ],
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ALL NYC ATTRACTIONS & POPULAR STREETS',
                        style: TextStyle(
                          color: _navy,
                          fontWeight: FontWeight.w900,
                          letterSpacing: .7,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${places.length} places available · choose a start in Nearby to see every matching stop within 2 miles',
                        style: const TextStyle(color: _muted, fontSize: 11),
                      ),
                      const SizedBox(height: 8),
                      for (final place in places)
                        Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              radius: 17,
                              backgroundColor: placeSymbolColor(place).withOpacity(.12),
                              child: Icon(
                                placeSymbol(place),
                                size: 18,
                                color: placeSymbolColor(place),
                              ),
                            ),
                            title: Text(
                              place.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${place.borough} · ${place.category}'), const SizedBox(height: 5), admissionBadge(place)]),
                            trailing: const Icon(Icons.directions_walk_rounded),
                            onTap: () => onSelectPlace(place),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}


class NycWeatherCard extends StatefulWidget {
  final Place place;
  const NycWeatherCard({super.key, required this.place});

  @override
  State<NycWeatherCard> createState() => _NycWeatherCardState();
}

class _NycWeatherCardState extends State<NycWeatherCard> {
  Map<String, dynamic>? weather;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _loadWeather();
  }

  @override
  void didUpdateWidget(covariant NycWeatherCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.place.id != widget.place.id) _loadWeather();
  }

  Future<void> _loadWeather() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': widget.place.lat.toString(),
        'longitude': widget.place.lng.toString(),
        'current': 'temperature_2m,relative_humidity_2m,apparent_temperature,precipitation,weather_code,wind_speed_10m',
        'daily': 'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max',
        'temperature_unit': 'fahrenheit',
        'wind_speed_unit': 'mph',
        'precipitation_unit': 'inch',
        'timezone': 'America/New_York',
        'forecast_days': '5',
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw Exception('Weather service returned ${response.statusCode}');
      }
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (mounted) setState(() { weather = decoded; loading = false; error = null; });
    } catch (_) {
      if (mounted) setState(() { loading = false; error = 'Weather is temporarily unavailable. Check your connection and try again.'; });
    }
  }

  String _description(int code) {
    if (code == 0) return 'Clear sky';
    if (code <= 3) return 'Partly cloudy';
    if (code == 45 || code == 48) return 'Foggy';
    if (code <= 57) return 'Drizzle';
    if (code <= 67) return 'Rain';
    if (code <= 77) return 'Snow';
    if (code <= 82) return 'Rain showers';
    if (code <= 86) return 'Snow showers';
    if (code >= 95) return 'Thunderstorms';
    return 'Variable conditions';
  }

  IconData _weatherIcon(int code) {
    if (code == 0) return Icons.wb_sunny_rounded;
    if (code <= 3) return Icons.cloud_queue_rounded;
    if (code <= 48) return Icons.cloud_rounded;
    if (code <= 67 || (code >= 80 && code <= 82)) return Icons.umbrella_rounded;
    if (code <= 77 || code <= 86) return Icons.ac_unit_rounded;
    if (code >= 95) return Icons.thunderstorm_rounded;
    return Icons.cloud_rounded;
  }

  String _weekday(String value) {
    final date = DateTime.parse(value);
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[date.weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xFF12345A), Color(0xFF2563A6), Color(0xFF4C83B8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [BoxShadow(color: Color(0x2210233F), blurRadius: 14, offset: Offset(0, 6))],
      ),
      child: loading
          ? const SizedBox(height: 118, child: Center(child: CircularProgressIndicator(color: Colors.white)))
          : error != null || weather == null
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('NYC WEATHER', style: TextStyle(color: Color(0xFFFFD166), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
                  const SizedBox(height: 8),
                  Text(error ?? 'Weather unavailable', style: const TextStyle(color: Colors.white, fontSize: 12)),
                  Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: _loadWeather, icon: const Icon(Icons.refresh, color: Colors.white), label: const Text('Retry', style: TextStyle(color: Colors.white)))),
                ])
              : _buildWeather(),
    );
  }

  Widget _buildWeather() {
    final current = weather!['current'] as Map<String, dynamic>;
    final daily = weather!['daily'] as Map<String, dynamic>;
    final temp = (current['temperature_2m'] as num).round();
    final feels = (current['apparent_temperature'] as num).round();
    final code = (current['weather_code'] as num).toInt();
    final wind = (current['wind_speed_10m'] as num).round();
    final humidity = (current['relative_humidity_2m'] as num).round();
    final rain = (current['precipitation'] as num).toDouble();
    final dates = (daily['time'] as List).cast<String>();
    final highs = (daily['temperature_2m_max'] as List).cast<num>();
    final lows = (daily['temperature_2m_min'] as List).cast<num>();
    final codes = (daily['weather_code'] as List).cast<num>();
    final rainChance = (daily['precipitation_probability_max'] as List).cast<num>();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const Text('NYC WEATHER', style: TextStyle(color: Color(0xFFFFD166), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
        IconButton(onPressed: _loadWeather, tooltip: 'Refresh weather', visualDensity: VisualDensity.compact, icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 19)),
      ]),
      Text('Around ${widget.place.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFDCEBFF), fontSize: 11)),
      const SizedBox(height: 7),
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Icon(_weatherIcon(code), color: const Color(0xFFFFD166), size: 48),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$temp°F', style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900, height: 1)),
          const SizedBox(height: 4),
          Text(_description(code), style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
          Text('Feels like $feels°F', style: const TextStyle(color: Color(0xFFDCEBFF), fontSize: 10)),
        ])),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 14, runSpacing: 5, children: [
        _WeatherMetric(icon: Icons.air_rounded, label: '$wind mph wind'),
        _WeatherMetric(icon: Icons.water_drop_outlined, label: '$humidity% humidity'),
        _WeatherMetric(icon: Icons.water_drop_outlined, label: '${rain.toStringAsFixed(2)} in rain'),
      ]),
      const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(color: Color(0x557FFFFFFF), height: 1)),
      const Text('5-DAY FORECAST', style: TextStyle(color: Color(0xFFFFD166), fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1)),
      const SizedBox(height: 8),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (var i = 0; i < dates.length && i < 5; i++)
          Expanded(child: Column(children: [
            Text(i == 0 ? 'Today' : _weekday(dates[i]), style: const TextStyle(color: Color(0xFFDCEBFF), fontSize: 9, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Icon(_weatherIcon(codes[i].toInt()), color: const Color(0xFFFFD166), size: 18),
            const SizedBox(height: 4),
            Text('${highs[i].round()}°', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
            Text('${lows[i].round()}°', style: const TextStyle(color: Color(0xFFDCEBFF), fontSize: 9)),
            Text('${rainChance[i].round()}% rain', style: const TextStyle(color: Color(0xFFDCEBFF), fontSize: 8)),
          ])),
      ]),
      const SizedBox(height: 8),
      const Text('Forecast by Open-Meteo · internet connection required', style: TextStyle(color: Color(0xFFCFDDF0), fontSize: 8)),
    ]);
  }
}

class _WeatherMetric extends StatelessWidget {
  final IconData icon;
  final String label;
  const _WeatherMetric({required this.icon, required this.label});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, color: const Color(0xFFDCEBFF), size: 13),
    const SizedBox(width: 4),
    Text(label, style: const TextStyle(color: Colors.white, fontSize: 9)),
  ]);
}

class _HomeTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color tint;
  final VoidCallback onTap;

  const _HomeTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tint,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE4EAF2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: tint,
                child: Icon(icon, color: _blue, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(color: _muted, fontSize: 10),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      );
}

class NearbyFinderPage extends StatefulWidget {
  final List<Place> places;
  final Set<String> saved;
  final Future<void> Function(Place) onSave;
  final String startPlaceId;
  final ValueChanged<Place> onStartChanged;

  const NearbyFinderPage({
    super.key,
    required this.places,
    required this.saved,
    required this.onSave,
    required this.startPlaceId,
    required this.onStartChanged,
  });

  @override
  State<NearbyFinderPage> createState() => _NearbyFinderPageState();
}

class _NearbyFinderPageState extends State<NearbyFinderPage> {
  late Place start;
  bool mapMode = false;
  bool showFood = true;
  bool selectionMode = false;
  bool mapRouteLoading = false;
  WalkingRoute? mapRoute;
  String? mapRouteError;
  String? mapRouteSourceName;
  String? mapRouteDestinationName;
  int _mapRouteRequest = 0;
  final Set<String> selected = {};

  @override
  void initState() {
    super.initState();
    start = _placeForId(widget.startPlaceId) ?? _defaultStart(widget.places);
  }

  Place? _placeForId(String id) {
    for (final place in widget.places) {
      if (place.id == id) return place;
    }
    return null;
  }

  @override
  void didUpdateWidget(covariant NearbyFinderPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.startPlaceId != widget.startPlaceId) {
      final next = _placeForId(widget.startPlaceId);
      if (next != null) {
        start = next;
        selected.clear();
        selectionMode = false;
        mapRoute = null;
        mapRouteError = null;
        mapRouteLoading = false;
        _mapRouteRequest++;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !mapMode) return;
          final stops = <Place>[start, ...tourStops];
          if (stops.length > 1) _loadMapRoute(stops, 1);
        });
      }
    }
  }

  Place _defaultStart(List<Place> places) => places.firstWhere(
        (place) => place.name == 'Port Authority Bus Terminal',
        orElse: () => places.firstWhere(
          (place) => place.name == 'Times Square',
          orElse: () => places.first,
        ),
      );

  List<Place> get nearby {
    // Include every catalogue place within 2 miles; there is no stop-count cap.
    final pool = widget.places
        .where((place) =>
            place.id != start.id && milesBetween(start, place) <= 2)
        .toList();
    final ordered = <Place>[];
    var current = start;
    while (pool.isNotEmpty) {
      pool.sort((a, b) =>
          milesBetween(current, a).compareTo(milesBetween(current, b)));
      current = pool.removeAt(0);
      ordered.add(current);
    }
    return ordered;
  }

  List<Place> get tourStops => selectionMode
      ? nearby.where((place) => selected.contains(place.id)).toList()
      : nearby;

  Future<void> _loadMapRoute(List<Place> stops, int destinationIndex) async {
    if (destinationIndex <= 0 || destinationIndex >= stops.length) return;
    final source = stops[destinationIndex - 1];
    final destination = stops[destinationIndex];
    final request = ++_mapRouteRequest;
    setState(() {
      mapRouteLoading = true;
      mapRoute = null;
      mapRouteError = null;
      mapRouteSourceName = source.name;
      mapRouteDestinationName = destination.name;
    });
    try {
      final result = await fetchWalkingRoute(source, destination);
      if (!mounted || request != _mapRouteRequest) return;
      if (result.points.length < 2) {
        throw Exception('The routing service returned no drawable walking path.');
      }
      setState(() {
        mapRoute = result;
        mapRouteLoading = false;
      });
    } catch (error) {
      if (!mounted || request != _mapRouteRequest) return;
      setState(() {
        mapRouteError = error.toString();
        mapRouteLoading = false;
      });
    }
  }

  void _toggleMapMode(List<Place> stops) {
    final next = !mapMode;
    setState(() {
      mapMode = next;
      mapRoute = null;
      mapRouteError = null;
      mapRouteLoading = false;
      _mapRouteRequest++;
    });
    if (next && stops.length > 1) {
      _loadMapRoute(stops, 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = nearby;
    final stops = <Place>[start, ...tourStops];
    return Scaffold(
      backgroundColor: const Color(0xFFEAF0F8),
      appBar: AppBar(
        title: const Text('Nearby attractions'),
        actions: [
          IconButton(
            tooltip: mapMode ? 'Show list' : 'Show street map',
            onPressed: () => _toggleMapMode(stops),
            icon: Icon(mapMode ? Icons.list_alt : Icons.map_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: DropdownButtonFormField<String>(
              value: start.id,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Choose starting location',
                prefixIcon: Icon(Icons.flag_outlined),
              ),
              items: widget.places
                  .map((place) => DropdownMenuItem(
                        value: place.id,
                        child: Text(
                          place.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ))
                  .toList(),
              onChanged: (id) {
                if (id == null) return;
                final next = widget.places.firstWhere((place) => place.id == id);
                setState(() {
                  start = next;
                  selected.clear();
                  selectionMode = false;
                  mapRoute = null;
                  mapRouteError = null;
                  mapRouteLoading = false;
                  _mapRouteRequest++;
                });
                widget.onStartChanged(next);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
            child: Row(
              children: [
                const Icon(Icons.radar, color: _blue, size: 19),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    '2-mile discovery radius · walking only',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
                Text(
                  '${list.length} places',
                  style: const TextStyle(
                    color: _blue,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          if (mapMode)
            Expanded(
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 2, 12, 6),
                    child: Text(
                      'Tap any place pin to open its walking leg from the previous stop.',
                      style: TextStyle(color: _muted, fontSize: 11),
                    ),
                  ),
                  if (mapRouteLoading)
                    const LinearProgressIndicator(minHeight: 3),
                  if (mapRoute != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
                      child: Card(
                        margin: EdgeInsets.zero,
                        child: ListTile(
                          dense: true,
                          leading: const Icon(Icons.route, color: _blue),
                          title: Text(
                            '${mapRouteSourceName ?? 'Previous stop'} → ${mapRouteDestinationName ?? 'Selected stop'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                          ),
                          subtitle: Text(
                            '${mapRoute!.miles.toStringAsFixed(2)} mi · ${mapRoute!.minutes} min walking',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: IconButton(
                            tooltip: 'Turn-by-turn directions',
                            icon: const Icon(Icons.directions_walk, color: _blue),
                            onPressed: () {
                              final index = stops.indexWhere((p) => p.name == mapRouteDestinationName);
                              if (index > 0) _showLeg(context, stops[index - 1], stops[index]);
                            },
                          ),
                        ),
                      ),
                    ),
                  if (mapRouteError != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
                      child: Text(
                        'Walking line unavailable. Tap another stop or retry. $mapRouteError',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _orange, fontSize: 10),
                      ),
                    ),
                  Expanded(
                    child: _TourMap(
                      places: stops,
                      source: start,
                      destination: null,
                      routePoints: mapRoute?.points ?? const [],
                      fitAll: true,
                      onPlaceTap: (index) {
                        if (index > 0 && index < stops.length) {
                          _loadMapRoute(stops, index);
                        }
                      },
                    ),
                  ),
                ],
              ),
            )
          else
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
                children: [
                  _StartCard(place: start),
                  for (var index = 0; index < list.length; index++)
                    _NearbyStopTile(
                      number: index + 1,
                      place: list[index],
                      previous: index == 0 ? start : list[index - 1],
                      selected:
                          !selectionMode || selected.contains(list[index].id),
                      saved: widget.saved.contains(list[index].id),
                      onSelect: (value) {
                        setState(() {
                          if (!selectionMode) {
                            selected.addAll(nearby.map((p) => p.id));
                            selectionMode = true;
                          }
                          if (value) {
                            selected.add(list[index].id);
                          } else {
                            selected.remove(list[index].id);
                          }
                          mapRoute = null;
                          mapRouteError = null;
                          mapRouteLoading = false;
                          _mapRouteRequest++;
                        });
                      },
                      onSave: () => widget.onSave(list[index]),
                      onNavigate: () =>
                          _showLeg(context, index == 0 ? start : list[index - 1], list[index]),
                    ),
                  SwitchListTile(
                    value: showFood,
                    onChanged: (value) => setState(() => showFood = value),
                    title: const Text('Show food and bakery suggestions'),
                    secondary: const Icon(Icons.restaurant, color: _orange),
                  ),
                  if (showFood)
                    for (final food in widget.places.where(
                      (place) =>
                          isFood(place) && milesBetween(start, place) <= 2,
                    ))
                      Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: placeSymbolColor(food).withOpacity(.13),
                            child: Icon(
                              placeSymbol(food),
                              color: placeSymbolColor(food),
                              size: 19,
                            ),
                          ),
                          title: Text(food.name),
                          subtitle: const Text('Food suggestion near your start · no attraction ticket'),
                          trailing: const Icon(Icons.directions_walk),
                          onTap: () => _showLeg(context, start, food),
                        ),
                      ),
                  const Padding(
                    padding: EdgeInsets.all(10),
                    child: Text(
                      'Walking distances and times are calculated from the online pedestrian route when available. If the routing service is unavailable, the app clearly labels its fallback estimate.',
                      style: TextStyle(color: _muted, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _toggleMapMode(stops),
        icon: Icon(mapMode ? Icons.list_alt : Icons.map),
        label: Text(mapMode ? 'Show list' : 'Show street map'),
      ),
    );
  }
}

class _StartCard extends StatelessWidget {
  final Place place;
  const _StartCard({required this.place});

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: const CircleAvatar(
            backgroundColor: _green,
            child: Icon(Icons.flag, color: Colors.white),
          ),
          title: Text(
            place.name,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text('START · ${place.borough}'),
        ),
      );
}

class _NearbyStopTile extends StatelessWidget {
  final int number;
  final Place place;
  final Place previous;
  final bool selected;
  final bool saved;
  final ValueChanged<bool> onSelect;
  final VoidCallback onSave;
  final VoidCallback onNavigate;

  const _NearbyStopTile({
    required this.number,
    required this.place,
    required this.previous,
    required this.selected,
    required this.saved,
    required this.onSelect,
    required this.onSave,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final approxMiles = milesBetween(previous, place) * 1.25;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: placeSymbolColor(place).withOpacity(.13),
              foregroundColor: placeSymbolColor(place),
              child: Icon(placeSymbol(place), size: 18),
            ),
            title: Text(
              place.name,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${place.borough} · ${place.category}'), const SizedBox(height: 5), admissionBadge(place)]),
            trailing: Wrap(
              spacing: 0,
              children: [
                IconButton(
                  tooltip: 'Save attraction',
                  onPressed: onSave,
                  icon: Icon(
                    saved ? Icons.bookmark : Icons.bookmark_border,
                    color: _blue,
                  ),
                ),
                Checkbox(value: selected, onChanged: (v) => onSelect(v ?? false)),
                IconButton(
                  tooltip: 'View this walking leg',
                  onPressed: onNavigate,
                  icon: const Icon(Icons.directions_walk, color: _blue),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              children: [
                const Icon(Icons.route, size: 15, color: _blue),
                const SizedBox(width: 6),
                Text(
                  'From previous stop · approx. ${approxMiles.toStringAsFixed(1)} mi · ${_estimatedMinutes(approxMiles)} min',
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _showLeg(BuildContext context, Place source, Place destination) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => WalkingLegPage(source: source, destination: destination),
    ),
  );
}

class WalkingLegPage extends StatefulWidget {
  final Place source;
  final Place destination;

  const WalkingLegPage({
    super.key,
    required this.source,
    required this.destination,
  });

  @override
  State<WalkingLegPage> createState() => _WalkingLegPageState();
}

class _WalkingLegPageState extends State<WalkingLegPage> {
  WalkingRoute? route;
  String? error;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _loadRoute();
  }

  Future<void> _loadRoute() async {
    setState(() {
      loading = true;
      error = null;
      route = null;
    });
    try {
      final result = await fetchWalkingRoute(widget.source, widget.destination);
      if (!mounted) return;
      setState(() {
        route = result;
        loading = false;
      });
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        error = exception.toString();
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Walking directions')),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _EndpointLine(
                        label: 'SOURCE',
                        place: widget.source,
                        color: _green,
                      ),
                      const Divider(height: 22),
                      _EndpointLine(
                        label: 'DESTINATION',
                        place: widget.destination,
                        color: _orange,
                      ),
                      if (route != null) ...[
                        const Divider(height: 22),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _SmallMetric(
                              value: '${route!.miles.toStringAsFixed(2)} mi',
                              label: 'WALK',
                            ),
                            _SmallMetric(
                              value: '${route!.minutes} min',
                              label: 'EST. TIME',
                            ),
                          ],
                        ),
                      ],
                      if (loading)
                        const Padding(
                          padding: EdgeInsets.only(top: 12),
                          child: LinearProgressIndicator(),
                        ),
                      if (error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Online walking route unavailable. No false road line is shown.\n$error',
                          style: const TextStyle(
                            color: _orange,
                            fontSize: 12,
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: _loadRoute,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Retry'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 250,
              child: _TourMap(
                places: [widget.source],
                source: widget.source,
                destination: widget.destination,
                routePoints: route?.points ?? const [],
                fitAll: true,
              ),
            ),
            Expanded(
              child: route == null || route!.steps.isEmpty
                  ? const Center(
                      child: Text(
                        'Turn-by-turn steps will appear when the online route is available.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _muted),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                      itemCount: route!.steps.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final step = route!.steps[index];
                        final distance = step.miles < 0.1
                            ? '${(step.miles * 5280).round()} ft'
                            : '${step.miles.toStringAsFixed(2)} mi';
                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                          leading: CircleAvatar(
                            radius: 17,
                            backgroundColor: const Color(0xFFEAF1FF),
                            child: Icon(step.icon, color: _blue, size: 19),
                          ),
                          title: Text(
                            step.instruction,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                          subtitle: step.street.isEmpty ? null : Text(
                            step.street,
                            style: const TextStyle(fontSize: 11, color: _muted),
                          ),
                          trailing: Text(
                            distance,
                            style: const TextStyle(fontSize: 11, color: _muted),
                          ),
                        );
                      },
                    ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        _openOsmDirections(widget.source, widget.destination),
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Open walking directions online'),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

class _EndpointLine extends StatelessWidget {
  final String label;
  final Place place;
  final Color color;

  const _EndpointLine({
    required this.label,
    required this.place,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(Icons.location_on, color: color),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .8,
                  ),
                ),
                Text(
                  place.name,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
}

class _SmallMetric extends StatelessWidget {
  final String value;
  final String label;

  const _SmallMetric({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: _navy,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              color: _muted,
              fontSize: 9,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      );
}

class _TourMap extends StatefulWidget {
  final List<Place> places;
  final Place source;
  final Place? destination;
  final List<LatLng> routePoints;
  final bool fitAll;
  final ValueChanged<int>? onPlaceTap;

  const _TourMap({
    required this.places,
    required this.source,
    required this.destination,
    this.routePoints = const [],
    this.fitAll = false,
    this.onPlaceTap,
  });

  @override
  State<_TourMap> createState() => _TourMapState();
}

class _TourMapState extends State<_TourMap> {
  final MapController controller = MapController();
  bool _mapReady = false;

  @override
  void didUpdateWidget(covariant _TourMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_mapReady && widget.fitAll && widget.places.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _mapReady) _fit();
      });
    }
  }

  void _handleMapReady() {
    _mapReady = true;
    _fit();
  }

  void _fit() {
    if (!_mapReady) return;
    final points = <LatLng>[
      ...widget.places.map((place) => LatLng(place.lat, place.lng)),
      if (widget.destination != null) LatLng(widget.destination!.lat, widget.destination!.lng),
      ...widget.routePoints,
    ];
    if (points.length < 2) {
      controller.move(
        LatLng(widget.source.lat, widget.source.lng),
        14,
      );
      return;
    }
    final bounds = LatLngBounds.fromPoints(points);
    controller.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.all(48),
        maxZoom: 16,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          FlutterMap(
        mapController: controller,
        options: MapOptions(
          initialCenter: LatLng(widget.source.lat, widget.source.lng),
          initialZoom: 14,
          onMapReady: _handleMapReady,
        ),
        children: [
          TileLayer(
            urlTemplate: _tileUrl,
            userAgentPackageName: 'com.example.karthik_nyc_tour',
            maxZoom: 19,
          ),
          if (widget.routePoints.length > 1)
            PolylineLayer(
              polylines: [
                Polyline(
                  points: widget.routePoints,
                  strokeWidth: 5,
                  color: _blue,
                ),
              ],
            ),
          MarkerLayer(
            markers: [
              for (var index = 0; index < widget.places.length; index++)
                Marker(
                  point: LatLng(
                    widget.places[index].lat,
                    widget.places[index].lng,
                  ),
                  width: 146,
                  height: 42,
                  child: GestureDetector(
                    onTap: widget.onPlaceTap == null ? null : () => widget.onPlaceTap!(index),
                    child: _MapPin(
                      label: _shortMapLabel(widget.places[index].name),
                      icon: placeSymbol(widget.places[index]),
                      color: index == 0 ? _green : placeSymbolColor(widget.places[index]),
                    ),
                  ),
                ),
              if (widget.destination != null)
                Marker(
                  point: LatLng(
                    widget.destination!.lat,
                    widget.destination!.lng,
                  ),
                  width: 146,
                  height: 42,
                  child: _MapPin(
                    label: _shortMapLabel(widget.destination!.name),
                    icon: placeSymbol(widget.destination!),
                    color: _orange,
                  ),
                ),
            ],
          ),
        ],
      ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: IgnorePointer(
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Card(
                  margin: EdgeInsets.zero,
                  color: Colors.white.withOpacity(.94),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 5,
                      children: const [
                        _LegendItem(icon: Icons.local_pizza_rounded, label: 'Pizza', color: Color(0xFFEA580C)),
                        _LegendItem(icon: Icons.lunch_dining_rounded, label: 'Taco', color: Color(0xFFB7791F)),
                        _LegendItem(icon: Icons.emoji_food_beverage_rounded, label: 'Chai', color: Color(0xFF8B5E3C)),
                        _LegendItem(icon: Icons.restaurant_rounded, label: 'Food', color: Color(0xFFDB6B32)),
                        _LegendItem(icon: Icons.signpost_rounded, label: 'Street', color: Color(0xFF7C3AED)),
                        _LegendItem(icon: Icons.place_rounded, label: 'Attraction', color: _blue),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
}

class _LegendItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _LegendItem({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 3),
          Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
        ],
      );
}

String _shortMapLabel(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  if (name.length <= 19) return name;
  if (words.length > 1) {
    final shortened = words.take(2).join(' ');
    return shortened.length <= 19 ? shortened : '${name.substring(0, 16)}…';
  }
  return '${name.substring(0, 16)}…';
}

class _MapPin extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const _MapPin({
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [
                BoxShadow(color: Color(0x33000000), blurRadius: 5),
              ],
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: Colors.white, size: 17),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color, width: 1.2),
                boxShadow: const [
                  BoxShadow(color: Color(0x22000000), blurRadius: 4),
                ],
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF10233F),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      );
}
class RoutePlanPage extends StatefulWidget {
  final List<Place> places;
  final String startPlaceId;
  final ValueChanged<Place> onStartChanged;

  const RoutePlanPage({
    super.key,
    required this.places,
    required this.startPlaceId,
    required this.onStartChanged,
  });

  @override
  State<RoutePlanPage> createState() => _RoutePlanPageState();
}

class _RoutePlanPageState extends State<RoutePlanPage> {
  late Place start;
  late List<Place> orderedStops;
  bool mapMode = true;
  bool routeLoading = false;
  WalkingRoute? activeRoute;
  String? routeError;
  int routeRequest = 0;
  int activeStopIndex = 1;
  final Map<int, WalkingRoute> routeCache = <int, WalkingRoute>{};

  @override
  void initState() {
    super.initState();
    start = _placeForId(widget.startPlaceId) ?? _defaultStart();
    orderedStops = _sequence(start);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && mapMode && orderedStops.length > 1) _loadLeg(1);
    });
  }

  Place? _placeForId(String id) {
    for (final place in widget.places) {
      if (place.id == id) return place;
    }
    return null;
  }

  Place _defaultStart() => widget.places.firstWhere(
        (place) => place.name == 'Port Authority Bus Terminal',
        orElse: () => widget.places.firstWhere(
          (place) => place.name == 'Times Square',
          orElse: () => widget.places.first,
        ),
      );

  @override
  void didUpdateWidget(covariant RoutePlanPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.startPlaceId != widget.startPlaceId) {
      final next = _placeForId(widget.startPlaceId);
      if (next != null) {
        start = next;
        orderedStops = _sequence(start);
        activeRoute = null;
        routeCache.clear();
        routeError = null;
        routeLoading = false;
        routeRequest++;
        activeStopIndex = 1;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && mapMode && orderedStops.length > 1) _loadLeg(1);
        });
      }
    }
  }

  List<Place> _sequence(Place source) {
    final pool = widget.places
        .where((place) =>
            place.id != source.id && milesBetween(source, place) <= 2)
        .toList();
    final result = <Place>[source];
    var current = source;
    while (pool.isNotEmpty) {
      pool.sort((a, b) =>
          milesBetween(current, a).compareTo(milesBetween(current, b)));
      current = pool.removeAt(0);
      result.add(current);
    }
    return result;
  }

  Future<void> _loadLeg(int destinationIndex) async {
    if (destinationIndex <= 0 || destinationIndex >= orderedStops.length) return;
    final source = orderedStops[destinationIndex - 1];
    final destination = orderedStops[destinationIndex];
    final request = ++routeRequest;

    // Selecting a numbered stop from the itinerary must always open the map.
    final cachedRoute = routeCache[destinationIndex];
    setState(() {
      mapMode = true;
      activeStopIndex = destinationIndex;
      activeRoute = cachedRoute;
      routeLoading = cachedRoute == null;
      routeError = null;
    });
    if (cachedRoute != null) return;

    try {
      final route = await fetchWalkingRoute(source, destination);
      if (!mounted || request != routeRequest) return;
      if (route.points.length < 2) {
        throw Exception('The routing service returned no drawable walking path.');
      }
      setState(() {
        activeRoute = route;
        routeCache[destinationIndex] = route;
        routeLoading = false;
      });
    } catch (_) {
      if (!mounted || request != routeRequest) return;
      setState(() {
        routeError = 'Walking route for ${source.name} to ${destination.name} is temporarily unavailable. Check your connection and retry.';
        routeLoading = false;
      });
    }
  }

  void _changeMapMode() {
    final next = !mapMode;
    setState(() {
      mapMode = next;
      routeRequest++;
      routeLoading = false;
      activeRoute = null;
      routeError = null;
    });
    if (next && orderedStops.length > 1) {
      _loadLeg(activeStopIndex.clamp(1, orderedStops.length - 1));
    }
  }

  void _changeStart(Place next) {
    setState(() {
      start = next;
      orderedStops = _sequence(start);
      activeRoute = null;
      routeCache.clear();
      routeError = null;
      routeLoading = false;
      routeRequest++;
      activeStopIndex = 1;
    });
    widget.onStartChanged(next);
    if (mapMode && orderedStops.length > 1) _loadLeg(1);
  }

  @override
  Widget build(BuildContext context) {
    final totalStops = orderedStops.length;
    final hasLeg = activeStopIndex > 0 && activeStopIndex < orderedStops.length;
    final source = hasLeg ? orderedStops[activeStopIndex - 1] : start;
    final destination = hasLeg ? orderedStops[activeStopIndex] : null;
    return Scaffold(
      backgroundColor: const Color(0xFFEAF0F8),
      appBar: AppBar(
        title: const Text('Your walking itinerary'),
        actions: [
          IconButton(
            tooltip: 'Start live walking tracker',
            icon: const Icon(Icons.my_location),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => LiveWalkingTrackerPage(startPlace: start),
              ),
            ),
          ),
          IconButton(
            tooltip: mapMode ? 'Show itinerary list' : 'Show street map',
            onPressed: _changeMapMode,
            icon: Icon(mapMode ? Icons.list_alt : Icons.map_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 10, 13, 7),
            child: DropdownButtonFormField<String>(
              value: start.id,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Choose your starting attraction',
                prefixIcon: Icon(Icons.flag_outlined),
              ),
              items: widget.places
                  .map((place) => DropdownMenuItem(
                        value: place.id,
                        child: Text(place.name, overflow: TextOverflow.ellipsis),
                      ))
                  .toList(),
              onChanged: (id) {
                if (id == null) return;
                _changeStart(widget.places.firstWhere((p) => p.id == id));
              },
            ),
          ),
          if (mapMode)
            Expanded(
              child: Column(
                children: [
                  if (routeLoading) const LinearProgressIndicator(minHeight: 3),
                  if (activeRoute != null && destination != null)
                    Card(
                      margin: const EdgeInsets.fromLTRB(10, 4, 10, 6),
                      child: ListTile(
                        dense: true,
                        leading: const Icon(Icons.directions_walk, color: _blue),
                        title: Text(
                          '${source.name} → ${destination.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                        subtitle: Text(
                          '${activeRoute!.miles.toStringAsFixed(2)} mi · ${activeRoute!.minutes} min walking · real pedestrian route',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: IconButton(
                          tooltip: 'Turn-by-turn directions',
                          icon: const Icon(Icons.list_alt, color: _blue),
                          onPressed: () => _showLeg(context, source, destination),
                        ),
                      ),
                    ),
                  if (routeError != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(routeError!, style: const TextStyle(color: _orange, fontSize: 11)),
                          ),
                          TextButton(onPressed: () => _loadLeg(activeStopIndex), child: const Text('Retry')),
                        ],
                      ),
                    ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 2, 12, 6),
                    child: Text(
                      'Tap a numbered stop to draw its walking route from the previous stop. No straight-line route is shown as a substitute.',
                      style: TextStyle(color: _muted, fontSize: 11),
                    ),
                  ),
                  Expanded(
                    child: _TourMap(
                      places: orderedStops,
                      source: start,
                      destination: null,
                      routePoints: activeRoute?.points ?? const [],
                      fitAll: true,
                      onPlaceTap: (index) {
                        if (index > 0 && index < orderedStops.length) _loadLeg(index);
                      },
                    ),
                  ),
                ],
              ),
            )
          else
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                children: [
                  Card(
                    color: _navy,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _WhiteMetric(value: '$totalStops', label: 'STOPS'),
                          const _WhiteMetric(value: '2 mi', label: 'DISCOVERY'),
                          const _WhiteMetric(value: 'Walk', label: 'MODE'),
                        ],
                      ),
                    ),
                  ),
                  for (var index = 0; index < orderedStops.length; index++)
                    _RouteStopTile(
                      index: index,
                      place: orderedStops[index],
                      previous: index == 0 ? null : orderedStops[index - 1],
                      actualRoute: routeCache[index],
                      onTap: index == 0 ? null : () => _loadLeg(index),
                    ),
                ],
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _changeMapMode,
        icon: Icon(mapMode ? Icons.list_alt : Icons.map),
        label: Text(mapMode ? 'Show itinerary' : 'Show street map'),
      ),
    );
  }
}


/// Live GPS walking tracker. Planned route and actual GPS trail are kept separate.
class LiveWalkingTrackerPage extends StatefulWidget {
  final Place startPlace;
  const LiveWalkingTrackerPage({super.key, required this.startPlace});

  @override
  State<LiveWalkingTrackerPage> createState() => _LiveWalkingTrackerPageState();
}

class _LiveWalkingTrackerPageState extends State<LiveWalkingTrackerPage> {
  final MapController _mapController = MapController();
  final List<LatLng> _trail = <LatLng>[];
  StreamSubscription<Position>? _subscription;
  Position? _current;
  bool _tracking = false;
  bool _paused = false;
  String? _message;
  DateTime? _startedAt;
  DateTime? _pausedAt;
  Duration _pausedTotal = Duration.zero;
  double _distanceMeters = 0;
  int _sessionId = 0;

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _startOrResume() async {
    setState(() => _message = null);
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      setState(() => _message = 'Turn on Location/GPS to track your walk.');
      return;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      setState(() => _message = 'Location permission is required. Enable it in Android Settings.');
      return;
    }
    if (!_tracking) {
      _trail.clear();
      _distanceMeters = 0;
      _pausedTotal = Duration.zero;
      _startedAt = DateTime.now();
      _sessionId++;
    } else if (_pausedAt != null) {
      _pausedTotal += DateTime.now().difference(_pausedAt!);
    }
    await _subscription?.cancel();
    setState(() {
      _tracking = true;
      _paused = false;
      _pausedAt = null;
    });
    const settings = LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 5,
    );
    _subscription = Geolocator.getPositionStream(locationSettings: settings).listen(
      (position) {
        if (!mounted || _paused) return;
        if (position.accuracy > 50) return;
        final point = LatLng(position.latitude, position.longitude);
        if (_trail.isNotEmpty) {
          final previous = _trail.last;
          final segment = const Distance().as(
            LengthUnit.Meter,
            previous,
            point,
          );
          // Reject implausible GPS jumps rather than inflating the walk distance.
          if (segment > 0 && segment < 250) _distanceMeters += segment;
        }
        setState(() {
          _current = position;
          if (_trail.isEmpty || _trail.last != point) _trail.add(point);
        });
        try {
          _mapController.move(point, 17);
        } catch (_) {}
      },
      onError: (Object error) {
        if (mounted) setState(() => _message = 'GPS update problem: $error');
      },
    );
  }

  Future<void> _pause() async {
    await _subscription?.cancel();
    _subscription = null;
    setState(() {
      _paused = true;
      _pausedAt = DateTime.now();
    });
  }

  Duration get _elapsed {
    if (_startedAt == null) return Duration.zero;
    final end = _paused && _pausedAt != null ? _pausedAt! : DateTime.now();
    return end.difference(_startedAt!) - _pausedTotal;
  }

  String _duration(Duration d) =>
      '${d.inHours.toString().padLeft(2, '0')}:${(d.inMinutes % 60).toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Future<void> _finish() async {
    await _subscription?.cancel();
    _subscription = null;
    final prefs = await SharedPreferences.getInstance();
    final record = <String, Object>{
      'startedAt': _startedAt?.toIso8601String() ?? DateTime.now().toIso8601String(),
      'finishedAt': DateTime.now().toIso8601String(),
      'origin': widget.startPlace.name,
      'distanceMeters': _distanceMeters,
      'durationSeconds': _elapsed.inSeconds,
      'points': _trail.map((p) => [p.latitude, p.longitude]).toList(),
    };
    final sessions = prefs.getStringList('nyc_walk_sessions') ?? <String>[];
    sessions.insert(0, jsonEncode(record));
    await prefs.setStringList('nyc_walk_sessions', sessions.take(30).toList());
    if (!mounted) return;
    setState(() {
      _tracking = false;
      _paused = false;
      _message = 'Walk saved on this device.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final miles = _distanceMeters / 1609.344;
    final elapsed = _elapsed;
    final mph = elapsed.inSeconds == 0 ? 0.0 : miles / (elapsed.inSeconds / 3600);
    final center = _current == null
        ? LatLng(widget.startPlace.lat, widget.startPlace.lng)
        : LatLng(_current!.latitude, _current!.longitude);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Live walking tracker'),
        actions: [
          IconButton(
            tooltip: 'Center on current location',
            onPressed: _current == null ? null : () => _mapController.move(center, 17),
            icon: const Icon(Icons.gps_fixed),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(initialCenter: center, initialZoom: 15),
              children: [
                TileLayer(
                  urlTemplate: _tileUrl,
                  userAgentPackageName: 'com.karthik.nyc_tour',
                ),
                if (_trail.length >= 2)
                  PolylineLayer(polylines: [
                    Polyline(points: List<LatLng>.unmodifiable(_trail), strokeWidth: 5, color: _green),
                  ]),
                MarkerLayer(markers: [
                  Marker(
                    point: center,
                    width: 46,
                    height: 46,
                    child: const Icon(Icons.my_location, color: _blue, size: 34),
                  ),
                ]),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Starting reference: ${widget.startPlace.name}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _WhiteMetric(value: miles.toStringAsFixed(2), label: 'MILES WALKED'),
                    _WhiteMetric(value: _duration(elapsed), label: 'ELAPSED'),
                    _WhiteMetric(value: mph.toStringAsFixed(1), label: 'AVG MPH'),
                  ],
                ),
                const SizedBox(height: 12),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_message!, style: const TextStyle(color: _orange)),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: !_tracking || _paused ? _startOrResume : _pause,
                        icon: Icon(!_tracking || _paused ? Icons.play_arrow : Icons.pause),
                        label: Text(!_tracking ? 'Start walk' : (_paused ? 'Resume' : 'Pause')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: !_tracking ? null : _finish,
                        icon: const Icon(Icons.flag),
                        label: const Text('Finish & save'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                const Text(
                  'GPS trail records your actual movement. It is separate from the planned pedestrian route. Keep this screen open during tracking.',
                  style: TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WhiteMetric extends StatelessWidget {
  final String value;
  final String label;

  const _WhiteMetric({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFD6E4FA),
              fontSize: 9,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      );
}

class _RouteStopTile extends StatelessWidget {
  final int index;
  final Place place;
  final Place? previous;
  final WalkingRoute? actualRoute;
  final VoidCallback? onTap;

  const _RouteStopTile({
    required this.index,
    required this.place,
    required this.previous,
    required this.actualRoute,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final double miles = previous == null ? 0.0 : milesBetween(previous!, place) * 1.25;
    final legText = index == 0
        ? 'START · ${place.borough}'
        : actualRoute != null
            ? 'From ${previous!.name} · ${actualRoute!.miles.toStringAsFixed(2)} mi · ${actualRoute!.minutes} min walking'
            : 'From ${previous!.name} · approx. ${miles.toStringAsFixed(1)} mi · ${_estimatedMinutes(miles)} min';
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: index == 0 ? _green : const Color(0xFFE5F0FF),
          foregroundColor: index == 0 ? Colors.white : _blue,
          child: Text(index == 0 ? 'S' : '$index'),
        ),
        title: Text(
          place.name,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(legText, maxLines: 2, overflow: TextOverflow.ellipsis), const SizedBox(height: 5), admissionBadge(place)]),
        trailing: index == 0
            ? null
            : IconButton(
                tooltip: 'View route from previous stop',
                onPressed: onTap,
                icon: const Icon(Icons.directions_walk, color: _blue),
              ),
        onTap: onTap,
      ),
    );
  }
}

class OfflineAssistantPage extends StatefulWidget {
  final List<Place> places;

  const OfflineAssistantPage({super.key, required this.places});

  @override
  State<OfflineAssistantPage> createState() => _OfflineAssistantPageState();
}

class _OfflineAssistantPageState extends State<OfflineAssistantPage> {
  final TextEditingController input = TextEditingController();
  final ScrollController scroll = ScrollController();
  final stt.SpeechToText speech = stt.SpeechToText();
  final FlutterTts tts = FlutterTts();
  final List<_ChatLine> messages = [
    const _ChatLine(
      false,
      'Hello! I am your Karthik NYC travel assistant. Ask me about nearby attractions, walking routes, food stops or a place summary. Attraction information is available offline.',
    ),
  ];
  bool listening = false;
  bool speaking = false;
  bool speechReady = false;

  @override
  void initState() {
    super.initState();
    _initVoice();
  }

  Future<void> _initVoice() async {
    try {
      speechReady = await speech.initialize(
        onStatus: (status) {
          if (mounted) setState(() => listening = status == 'listening');
        },
        onError: (_) {
          if (mounted) setState(() => listening = false);
        },
      );
      await tts.setLanguage('en-US');
      await tts.setSpeechRate(0.48);
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Place? _findPlace(String query) {
    final value = query.toLowerCase();
    for (final place in widget.places) {
      if (value.contains(place.name.toLowerCase())) return place;
    }
    return null;
  }

  List<Place> _nearby(Place source) {
    final pool = widget.places
        .where((place) =>
            place.id != source.id && milesBetween(source, place) <= 2)
        .toList();
    final result = <Place>[];
    var current = source;
    while (pool.isNotEmpty) {
      pool.sort((a, b) =>
          milesBetween(current, a).compareTo(milesBetween(current, b)));
      current = pool.removeAt(0);
      result.add(current);
    }
    return result;
  }

  String _answer(String query) {
    final value = query.toLowerCase();
    final place = _findPlace(query);
    if (value == 'hi' ||
        value == 'hello' ||
        value.contains('help') ||
        value.contains('what can you')) {
      return 'Try: “What is near Times Square?”, “Find food near Grand Central Terminal”, or “Tell me about Central Park”.';
    }
    if (place != null &&
        (value.contains('near') ||
            value.contains('around') ||
            value.contains('route') ||
            value.contains('walk') ||
            value.contains('food') ||
            value.contains('from '))) {
      final nearby = _nearby(place);
      final list = value.contains('food')
          ? nearby.where(isFood).toList()
          : nearby;
      if (list.isEmpty) {
        return 'I could not find matching places within 2 miles of ${place.name} in the offline catalogue.';
      }
      final lines = <String>[];
      for (var index = 0; index < math.min(8, list.length); index++) {
        final previous = index == 0 ? place : list[index - 1];
        final miles = milesBetween(previous, list[index]) * 1.25;
        lines.add(
          '${index + 1}. ${list[index].name} — approx. ${miles.toStringAsFixed(1)} mi / ${_estimatedMinutes(miles)} min from the previous stop.',
        );
      }
      return 'Starting at ${place.name}, here are nearby ${value.contains('food') ? 'food places' : 'attractions'} within 2 miles, ordered by nearest next stop:\n${lines.join('\n')}\n\nTap a walking leg in the Routes tab to request an online pedestrian route.';
    }
    if (place != null) {
      return '${place.name} is in ${place.borough}. ${place.description}';
    }
    if (value.contains('weather')) {
      return 'Live NYC weather and a 5-day forecast are available in the weather card on the Home screen when you are online. Weather data is not cached for offline use.';
    }
    return 'I could not match that to the offline NYC catalogue. Try Times Square, Grand Central Terminal, Port Authority, Central Park, 9/11 Memorial or Statue of Liberty.';
  }

  Future<void> _send([String? value]) async {
    final query = (value ?? input.text).trim();
    if (query.isEmpty) return;
    input.clear();
    setState(() {
      messages.add(_ChatLine(true, query));
      messages.add(_ChatLine(false, _answer(query)));
    });
    await Future.delayed(const Duration(milliseconds: 80));
    if (scroll.hasClients) {
      scroll.animateTo(
        scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _listen() async {
    if (!speechReady) {
      await _initVoice();
      if (!speechReady && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Speech recognition unavailable. Check microphone permission.',
            ),
          ),
        );
        return;
      }
    }
    if (listening) {
      await speech.stop();
      setState(() => listening = false);
      return;
    }
    await speech.listen(
      onResult: (result) {
        input.text = result.recognizedWords;
        if (result.finalResult) _send(result.recognizedWords);
        if (mounted) setState(() {});
      },
      listenFor: const Duration(seconds: 25),
      pauseFor: const Duration(seconds: 3),
      partialResults: true,
      localeId: 'en_US',
    );
    if (mounted) setState(() => listening = true);
  }

  Future<void> _speak() async {
    if (speaking) {
      await tts.stop();
      setState(() => speaking = false);
      return;
    }
    final last = messages.lastWhere((message) => !message.user);
    setState(() => speaking = true);
    await tts.speak(last.text);
    if (mounted) setState(() => speaking = false);
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    speech.stop();
    tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFEAF0F8),
        appBar: AppBar(
          leading: const Padding(
            padding: EdgeInsets.all(7),
            child: AstraNycMark(size: 34),
          ),
          title: const Text('NYC AI assistant'),
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 12, top: 15, bottom: 15),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFE4F5EC),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Center(
                child: Text(
                  'OFFLINE',
                  style: TextStyle(
                    color: _green,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: scroll,
                padding: const EdgeInsets.all(12),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final message = messages[index];
                  return Align(
                    alignment: message.user
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * .86,
                      ),
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: message.user ? _blue : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: message.user
                            ? null
                            : Border.all(color: const Color(0xFFE5EAF1)),
                      ),
                      child: Text(
                        message.text,
                        style: TextStyle(
                          color: message.user ? Colors.white : _ink,
                          height: 1.35,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: [
                  ActionChip(
                    label: const Text('Nearby from Grand Central'),
                    onPressed: () => _send(
                      'What attractions are near Grand Central Terminal?',
                    ),
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    label: const Text('Food near Times Square'),
                    onPressed: () => _send('Find food near Times Square'),
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    label: const Text('Central Park'),
                    onPressed: () => _send('Tell me about Central Park'),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Row(
                  children: [
                    IconButton.filledTonal(
                      onPressed: _listen,
                      icon: Icon(
                        listening ? Icons.stop : Icons.mic,
                        color: listening ? Colors.red : _blue,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: TextField(
                        controller: input,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(
                          hintText: 'Ask about New York…',
                        ),
                      ),
                    ),
                    IconButton.filled(
                      onPressed: () => _send(),
                      icon: const Icon(Icons.send),
                    ),
                    IconButton(
                      onPressed: _speak,
                      tooltip: 'Read last answer aloud',
                      icon: Icon(
                        speaking ? Icons.volume_off : Icons.volume_up,
                        color: _blue,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

class _ChatLine {
  final bool user;
  final String text;
  const _ChatLine(this.user, this.text);
}
