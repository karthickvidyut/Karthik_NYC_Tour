import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tour_screens.dart';
import 'discovery_services_page.dart';

void main() => runApp(const KarthikNycApp());

class Place {
  final String id;
  final String name;
  final String borough;
  final String category;
  final String description;
  final double lat;
  final double lng;

  const Place({
    required this.id,
    required this.name,
    required this.borough,
    required this.category,
    required this.description,
    required this.lat,
    required this.lng,
  });

  factory Place.fromJson(Map<String, dynamic> json) => Place(
        id: json['id'] as String,
        name: json['name'] as String,
        borough: json['borough'] as String,
        category: json['category'] as String,
        lat: (json['lat'] as num).toDouble(),
        lng: (json['lng'] as num).toDouble(),
        description: json['description'] as String? ?? '',
      );
}

class KarthikNycApp extends StatelessWidget {
  const KarthikNycApp({super.key});

  static const navy = Color(0xFF10233F);
  static const blue = Color(0xFF2563EB);
  static const background = Color(0xFFEAF0F8);

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: blue,
      brightness: Brightness.light,
      surface: Colors.white,
    );
    return MaterialApp(
      title: 'Karthik NYC Tour',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: background,
        appBarTheme: const AppBarTheme(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 1,
          margin: const EdgeInsets.symmetric(vertical: 5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE5EAF1)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF8FAFF),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFDCE3ED)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFDCE3ED)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: blue, width: 1.5),
          ),
        ),
      ),
      home: const TourShell(),
    );
  }
}

class TourShell extends StatefulWidget {
  const TourShell({super.key});

  @override
  State<TourShell> createState() => _TourShellState();
}

class _TourShellState extends State<TourShell> {
  List<Place> places = [];
  Set<String> saved = {};
  Set<String> visited = {};
  int tab = 0;
  String? selectedStartPlaceId;
  bool loading = true;
  String? loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await rootBundle.loadString('assets/places.json');
      final decoded = jsonDecode(raw) as List<dynamic>;
      places = decoded
          .map((item) => Place.fromJson(item as Map<String, dynamic>))
          .toList();

      // Keep the existing catalogue and add the same useful local start/food
      // suggestions only when they are not already present in the JSON file.
      const extras = <Place>[
        Place(
          id: 'place-102',
          name: 'Port Authority Bus Terminal',
          borough: 'Manhattan',
          category: 'Transit Hub',
          lat: 40.7560,
          lng: -73.9903,
          description:
              'Major Midtown bus terminal near Times Square and the Theatre District.',
        ),
        Place(
          id: 'place-103',
          name: 'Vessel',
          borough: 'Manhattan',
          category: 'Landmark',
          lat: 40.7538,
          lng: -74.0022,
          description:
              'Sculptural landmark at Hudson Yards. Check current public access before visiting.',
        ),
        Place(
          id: 'place-104',
          name: 'Oculus',
          borough: 'Manhattan',
          category: 'Architecture',
          lat: 40.7116,
          lng: -74.0116,
          description:
              'World Trade Center transportation hub near the 9/11 Memorial.',
        ),
        Place(
          id: 'place-105',
          name: 'Rockefeller Center',
          borough: 'Manhattan',
          category: 'Landmark',
          lat: 40.7587,
          lng: -73.9787,
          description:
              'Midtown complex with public plazas, shops and Top of the Rock.',
        ),
        Place(
          id: 'food-1',
          name: 'Katz’s Delicatessen',
          borough: 'Lower East Side',
          category: 'Food & Market',
          lat: 40.7223,
          lng: -73.9874,
          description: 'Famous Lower East Side delicatessen.',
        ),
        Place(
          id: 'food-2',
          name: 'Russ & Daughters Cafe',
          borough: 'Lower East Side',
          category: 'Food & Market',
          lat: 40.7229,
          lng: -73.9882,
          description: 'Cafe serving classic New York appetizing and deli dishes.',
        ),
        Place(
          id: 'food-3',
          name: 'Eataly Flatiron',
          borough: 'Flatiron',
          category: 'Food & Market',
          lat: 40.7418,
          lng: -73.9896,
          description: 'Italian food hall, market and restaurants.',
        ),
        Place(
          id: 'food-4',
          name: 'Ess-a-Bagel',
          borough: 'Midtown East',
          category: 'Food & Market',
          lat: 40.7550,
          lng: -73.9720,
          description: 'New York bagel shop.',
        ),
        Place(
          id: 'food-5',
          name: 'Urbanspace Vanderbilt',
          borough: 'Midtown East',
          category: 'Food & Market',
          lat: 40.7520,
          lng: -73.9755,
          description: 'Food hall near Grand Central Terminal.',
        ),
        Place(
          id: 'food-6',
          name: 'The Halal Guys',
          borough: 'Midtown',
          category: 'Food & Market',
          lat: 40.7618,
          lng: -73.9793,
          description: 'Popular Midtown street-food stand.',
        ),
        Place(
          id: 'food-7',
          name: 'Junior’s Restaurant',
          borough: 'Times Square',
          category: 'Food & Market',
          lat: 40.7564,
          lng: -73.9863,
          description: 'Restaurant known for New York cheesecake.',
        ),
        Place(
          id: 'food-8',
          name: 'Time Out Market New York',
          borough: 'DUMBO',
          category: 'Food & Market',
          lat: 40.7033,
          lng: -73.9894,
          description: 'DUMBO food hall with multiple vendors.',
        ),
        Place(
          id: 'street-broadway',
          name: 'Broadway – Times Square',
          borough: 'Times Square',
          category: 'Popular Street',
          lat: 40.7580,
          lng: -73.9855,
          description: 'Popular Broadway stretch at Times Square; this pin is a representative access point.',
        ),
        Place(
          id: 'street-fifth-ave',
          name: 'Fifth Avenue – Midtown',
          borough: 'Midtown Manhattan',
          category: 'Popular Street',
          lat: 40.7580,
          lng: -73.9760,
          description: 'Fifth Avenue near Rockefeller Center; representative access point.',
        ),
        Place(
          id: 'street-42nd',
          name: '42nd Street',
          borough: 'Midtown Manhattan',
          category: 'Popular Street',
          lat: 40.7527,
          lng: -73.9772,
          description: 'Popular 42nd Street corridor near Grand Central Terminal.',
        ),
        Place(
          id: 'street-34th',
          name: '34th Street',
          borough: 'Midtown Manhattan',
          category: 'Popular Street',
          lat: 40.7500,
          lng: -73.9890,
          description: '34th Street near Herald Square; representative access point.',
        ),
        Place(
          id: 'street-14th',
          name: '14th Street',
          borough: 'Manhattan',
          category: 'Popular Street',
          lat: 40.7370,
          lng: -73.9900,
          description: 'Popular 14th Street corridor near Union Square.',
        ),
        Place(
          id: 'street-wall',
          name: 'Wall Street',
          borough: 'Financial District',
          category: 'Popular Street',
          lat: 40.7060,
          lng: -74.0090,
          description: 'Historic Wall Street in the Financial District; representative access point.',
        ),
        Place(
          id: 'street-canal',
          name: 'Canal Street',
          borough: 'Chinatown',
          category: 'Popular Street',
          lat: 40.7180,
          lng: -74.0000,
          description: 'Well-known Canal Street corridor in Chinatown.',
        ),
        Place(
          id: 'street-houston',
          name: 'Houston Street',
          borough: 'Lower Manhattan',
          category: 'Popular Street',
          lat: 40.7240,
          lng: -73.9990,
          description: 'Houston Street near the Lower East Side and SoHo.',
        ),
        Place(
          id: 'street-bowery',
          name: 'The Bowery',
          borough: 'Lower Manhattan',
          category: 'Popular Street',
          lat: 40.7240,
          lng: -73.9920,
          description: 'Historic Bowery corridor; representative access point.',
        ),
        Place(
          id: 'street-madison',
          name: 'Madison Avenue',
          borough: 'Midtown East',
          category: 'Popular Street',
          lat: 40.7580,
          lng: -73.9740,
          description: 'Madison Avenue near Midtown East; representative access point.',
        ),
        Place(
          id: 'street-park',
          name: 'Park Avenue',
          borough: 'Midtown East',
          category: 'Popular Street',
          lat: 40.7520,
          lng: -73.9770,
          description: 'Park Avenue near Grand Central Terminal; representative access point.',
        ),
        Place(
          id: 'street-lexington',
          name: 'Lexington Avenue',
          borough: 'Midtown East',
          category: 'Popular Street',
          lat: 40.7520,
          lng: -73.9740,
          description: 'Lexington Avenue near Grand Central Terminal; representative access point.',
        ),
        Place(
          id: 'street-eighth',
          name: 'Eighth Avenue',
          borough: 'Midtown West',
          category: 'Popular Street',
          lat: 40.7580,
          lng: -73.9890,
          description: 'Eighth Avenue near the Theatre District; representative access point.',
        ),
        Place(
          id: 'street-christopher',
          name: 'Christopher Street',
          borough: 'West Village',
          category: 'Popular Street',
          lat: 40.7330,
          lng: -74.0020,
          description: 'Christopher Street in the West Village; representative access point.',
        ),
        Place(
          id: 'street-stone',
          name: 'Stone Street',
          borough: 'Financial District',
          category: 'Popular Street',
          lat: 40.7040,
          lng: -74.0100,
          description: 'Historic pedestrian-friendly Stone Street in the Financial District.',
        ),
      ];
      for (final place in extras) {
        if (!places.any((item) => item.id == place.id)) {
          places.add(place);
        }
      }

      selectedStartPlaceId ??= places.firstWhere(
        (place) => place.name == 'Port Authority Bus Terminal',
        orElse: () => places.firstWhere(
          (place) => place.name == 'Times Square',
          orElse: () => places.first,
        ),
      ).id;

      final prefs = await SharedPreferences.getInstance();
      saved = (prefs.getStringList('saved') ?? <String>[]).toSet();
      visited = (prefs.getStringList('visited') ?? <String>[]).toSet();
    } catch (error) {
      loadError = error.toString();
      debugPrint('Places load error: $error');
    }
    if (mounted) setState(() => loading = false);
  }

  void _setStartingPlace(Place place) {
    if (selectedStartPlaceId == place.id) return;
    setState(() => selectedStartPlaceId = place.id);
  }

  Future<void> toggleSaved(Place place) async {
    setState(() {
      if (!saved.add(place.id)) saved.remove(place.id);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('saved', saved.toList());
  }

  Future<void> toggleVisited(Place place) async {
    setState(() {
      if (!visited.add(place.id)) visited.remove(place.id);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('visited', visited.toList());
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (places.isEmpty) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load assets/places.json.\n$loadError'),
          ),
        ),
      );
    }

    final pages = <Widget>[
      HomeDashboard(
        places: places,
        startPlace: places.firstWhere(
          (place) => place.id == (selectedStartPlaceId ?? places.first.id),
          orElse: () => places.first,
        ),
        savedCount: saved.length,
        visitedCount: visited.length,
        onTab: (index) => setState(() => tab = index),
        onSelectPlace: (place) {
          _setStartingPlace(place);
          setState(() => tab = 1);
        },
      ),
      NearbyFinderPage(
        places: places,
        saved: saved,
        onSave: toggleSaved,
        startPlaceId: selectedStartPlaceId ?? places.first.id,
        onStartChanged: _setStartingPlace,
      ),
      RoutePlanPage(
        places: places,
        startPlaceId: selectedStartPlaceId ?? places.first.id,
        onStartChanged: _setStartingPlace,
      ),
      OfflineAssistantPage(places: places),
      SavedPlacesPage(
        places: places,
        saved: saved,
        visited: visited,
        onSave: toggleSaved,
        onVisit: toggleVisited,
      ),
      DiscoveryServicesPage(
        originName: places.firstWhere(
          (place) => place.id == (selectedStartPlaceId ?? places.first.id),
          orElse: () => places.first,
        ).name,
        latitude: places.firstWhere(
          (place) => place.id == (selectedStartPlaceId ?? places.first.id),
          orElse: () => places.first,
        ).lat,
        longitude: places.firstWhere(
          (place) => place.id == (selectedStartPlaceId ?? places.first.id),
          orElse: () => places.first,
        ).lng,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        backgroundColor: const Color(0xFFF8FAFF),
        indicatorColor: const Color(0xFFD9E5FF),
        onDestinationSelected: (index) => setState(() => tab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.location_searching),
            selectedIcon: Icon(Icons.radar),
            label: 'Nearby',
          ),
          NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route),
            label: 'Routes',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'Assistant',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_outline),
            selectedIcon: Icon(Icons.bookmark),
            label: 'Saved',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Discover',
          ),
        ],
      ),
    );
  }
}

class SavedPlacesPage extends StatelessWidget {
  final List<Place> places;
  final Set<String> saved;
  final Set<String> visited;
  final Future<void> Function(Place) onSave;
  final Future<void> Function(Place) onVisit;

  const SavedPlacesPage({
    super.key,
    required this.places,
    required this.saved,
    required this.visited,
    required this.onSave,
    required this.onVisit,
  });

  @override
  Widget build(BuildContext context) {
    final list = places
        .where((place) =>
            saved.contains(place.id) || visited.contains(place.id))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Saved & visited places')),
      body: list.isEmpty
          ? const Center(
              child: Text(
                'Save attractions or mark them visited to see them here.',
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (context, index) {
                final place = list[index];
                final isVisited = visited.contains(place.id);
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFFE5F0FF),
                      child: Icon(
                        isVisited ? Icons.check : Icons.place,
                        color: isVisited
                            ? const Color(0xFF16A34A)
                            : KarthikNycApp.blue,
                      ),
                    ),
                    title: Text(
                      place.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${place.borough} · ${place.category}'),
                    trailing: Wrap(
                      children: [
                        IconButton(
                          tooltip: 'Save place',
                          onPressed: () => onSave(place),
                          icon: Icon(
                            saved.contains(place.id)
                                ? Icons.bookmark
                                : Icons.bookmark_border,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Mark visited',
                          onPressed: () => onVisit(place),
                          icon: Icon(
                            isVisited
                                ? Icons.check_circle
                                : Icons.check_circle_outline,
                            color: isVisited
                                ? const Color(0xFF16A34A)
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
