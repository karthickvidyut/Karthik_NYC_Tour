import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'tour_screens.dart';

void main() => runApp(const KarthikNycApp());

class Place {
  final String id, name, borough, category, description;
  final double lat, lng;
  const Place({required this.id, required this.name, required this.borough, required this.category, required this.lat, required this.lng, required this.description});
  factory Place.fromJson(Map<String, dynamic> j) => Place(
    id: j['id'] as String, name: j['name'] as String,
    borough: j['borough'] as String, category: j['category'] as String,
    lat: (j['lat'] as num).toDouble(), lng: (j['lng'] as num).toDouble(),
    description: j['description'] as String,
  );
}

class KarthikNycApp extends StatelessWidget {
  const KarthikNycApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Karthik NYC Tour', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff176ee8)),
      scaffoldBackgroundColor: const Color(0xfff3f6fb)),
    home: const TourShell(),
  );
}

class TourShell extends StatefulWidget {
  const TourShell({super.key});
  @override State<TourShell> createState() => _TourShellState();
}
class _TourShellState extends State<TourShell> {
  List<Place> places = [];
  Set<String> saved = {}, visited = {};
  int tab = 0;
  bool loading = true;
  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final raw = await rootBundle.loadString('assets/places.json');
      places = (jsonDecode(raw) as List).map((e) => Place.fromJson(e as Map<String, dynamic>)).toList();
      // Useful start points added locally so existing attraction data is preserved.
      final extra = <Place>[
        const Place(id: 'place-102', name: 'Port Authority Bus Terminal', borough: 'Manhattan', category: 'Transit Hub', lat: 40.7560, lng: -73.9903, description: 'Major Midtown bus terminal near Times Square and the Theatre District.'),
        const Place(id: 'place-103', name: 'Vessel', borough: 'Manhattan', category: 'Landmark', lat: 40.7538, lng: -74.0022, description: 'Sculptural landmark at Hudson Yards. Check current public access before visiting.'),
        const Place(id: 'place-104', name: 'Oculus', borough: 'Manhattan', category: 'Architecture', lat: 40.7116, lng: -74.0116, description: 'World Trade Center transportation hub near the 9/11 Memorial.'),
        const Place(id: 'place-105', name: 'Rockefeller Center', borough: 'Manhattan', category: 'Landmark', lat: 40.7587, lng: -73.9787, description: 'Midtown complex with public plazas, shops and Top of the Rock.'),
        const Place(id: 'food-1', name: 'Katz’s Delicatessen', borough: 'Lower East Side', category: 'Food & Market', lat: 40.7223, lng: -73.9874, description: 'Famous Lower East Side delicatessen. Check current opening hours.'),
        const Place(id: 'food-2', name: 'Russ & Daughters Cafe', borough: 'Lower East Side', category: 'Food & Market', lat: 40.7229, lng: -73.9882, description: 'Cafe serving classic New York appetizing and deli dishes.'),
        const Place(id: 'food-3', name: 'Eataly Flatiron', borough: 'Flatiron', category: 'Food & Market', lat: 40.7418, lng: -73.9896, description: 'Italian food hall, market and restaurants.'),
        const Place(id: 'food-4', name: 'Ess-a-Bagel', borough: 'Midtown East', category: 'Food & Market', lat: 40.7550, lng: -73.9720, description: 'New York bagel shop. Check current opening hours.'),
        const Place(id: 'food-5', name: 'Urbanspace Vanderbilt', borough: 'Midtown East', category: 'Food & Market', lat: 40.7520, lng: -73.9755, description: 'Food hall near Grand Central Terminal.'),
        const Place(id: 'food-6', name: 'The Halal Guys', borough: 'Midtown', category: 'Food & Market', lat: 40.7618, lng: -73.9793, description: 'Popular Midtown street-food stand. Check current hours.'),
        const Place(id: 'food-7', name: 'Junior’s Restaurant', borough: 'Times Square', category: 'Food & Market', lat: 40.7564, lng: -73.9863, description: 'Restaurant known for New York cheesecake.'),
        const Place(id: 'food-8', name: 'Time Out Market New York', borough: 'DUMBO', category: 'Food & Market', lat: 40.7033, lng: -73.9894, description: 'DUMBO food hall with multiple vendors.'),
      ];
      for (final p in extra) { if (!places.any((x) => x.id == p.id)) places.add(p); }
      final prefs = await SharedPreferences.getInstance();
      saved = (prefs.getStringList('saved') ?? []).toSet();
      visited = (prefs.getStringList('visited') ?? []).toSet();
    } catch (e) { debugPrint('Places load error: $e'); }
    if (mounted) setState(() => loading = false);
  }

  Future<void> toggleSaved(Place p) async {
    setState(() { if (!saved.add(p.id)) saved.remove(p.id); });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('saved', saved.toList());
  }
  Future<void> toggleVisited(Place p) async {
    setState(() { if (!visited.add(p.id)) visited.remove(p.id); });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('visited', visited.toList());
  }

  @override Widget build(BuildContext context) {
    if (loading) return const Scaffold(backgroundColor: Color(0xff071a3d), body: Center(child: CircularProgressIndicator(color: Colors.white)));
    final pages = <Widget>[
      HomeDashboard(places: places, savedCount: saved.length, visitedCount: visited.length, onTab: (i) => setState(() => tab = i)),
      NearbyFinderPage(places: places, saved: saved, onSave: toggleSaved),
      RoutePlanPage(places: places),
      OfflineAssistantPage(places: places),
      SavedPlacesPage(places: places, saved: saved, visited: visited, onSave: toggleSaved, onVisit: toggleVisited),
    ];
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab, backgroundColor: Colors.white, indicatorColor: const Color(0xffdceaff),
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.location_searching), label: 'Nearby'),
          NavigationDestination(icon: Icon(Icons.route_outlined), selectedIcon: Icon(Icons.route), label: 'Routes'),
          NavigationDestination(icon: Icon(Icons.smart_toy_outlined), selectedIcon: Icon(Icons.smart_toy), label: 'AI Assistant'),
          NavigationDestination(icon: Icon(Icons.bookmark_outline), selectedIcon: Icon(Icons.bookmark), label: 'Saved'),
        ],
      ),
    );
  }
}

class SavedPlacesPage extends StatelessWidget {
  final List<Place> places;
  final Set<String> saved, visited;
  final Future<void> Function(Place) onSave, onVisit;
  const SavedPlacesPage({super.key, required this.places, required this.saved, required this.visited, required this.onSave, required this.onVisit});
  @override Widget build(BuildContext context) {
    final list = places.where((p) => saved.contains(p.id) || visited.contains(p.id)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Saved & visited places')),
      body: list.isEmpty ? const Center(child: Text('Save attractions or mark them visited to see them here.')) :
      ListView.builder(padding: const EdgeInsets.all(12), itemCount: list.length, itemBuilder: (context, i) {
        final p = list[i];
        return Card(child: ListTile(
          leading: CircleAvatar(child: Icon(visited.contains(p.id) ? Icons.check : Icons.place)),
          title: Text(p.name), subtitle: Text('${p.borough} · ${p.category}'),
          trailing: Wrap(children: [
            IconButton(onPressed: () => onSave(p), icon: Icon(saved.contains(p.id) ? Icons.bookmark : Icons.bookmark_border)),
            IconButton(onPressed: () => onVisit(p), icon: Icon(visited.contains(p.id) ? Icons.check_circle : Icons.check_circle_outline)),
          ]),
        ));
      }),
    );
  }
}
