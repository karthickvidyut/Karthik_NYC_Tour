import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'services/food_service.dart';
import 'services/offline_service.dart';
import 'services/photo_spot_service.dart';
import 'services/restroom_service.dart';
import 'services/transport_service.dart';

/// Combined screen for the five discovery services already in lib/services/.
/// Pass the currently selected start-place coordinates from the app shell.
class DiscoveryServicesPage extends StatefulWidget {
  final double latitude;
  final double longitude;

  const DiscoveryServicesPage({
    super.key,
    required this.latitude,
    required this.longitude,
  });

  @override
  State<DiscoveryServicesPage> createState() => _DiscoveryServicesPageState();
}

class _DiscoveryServicesPageState extends State<DiscoveryServicesPage> {
  final _food = FoodService();
  final _restrooms = RestroomService();
  final _photos = PhotoSpotService();
  final _transport = TransportService();
  final _offline = OfflineService();

  List<FoodPlace> food = const [];
  List<RestroomPlace> restrooms = const [];
  List<PhotoSpot> photos = const [];
  List<TransitStop> transit = const [];
  bool loading = false;
  String? error;
  DateTime? lastUpdated;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant DiscoveryServicesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude) {
      _load();
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      loading = true;
      error = null;
    });

    final failures = <String>[];

    // Load each category independently. A temporary Overpass failure for one
    // category must not hide successful results from the other categories.
    Future<List<T>> loadOrCache<T>(
      String label,
      Future<List<T>> Function() fetch,
      Future<List<T>?> Function() readCache,
      void Function(List<T>) assign,
    ) async {
      try {
        final value = await fetch();
        assign(value);
        return value;
      } catch (e) {
        final cached = await readCache();
        if (cached != null && cached.isNotEmpty) {
          assign(cached);
          failures.add('$label: showing saved results');
          return cached;
        }
        assign(<T>[]);
        failures.add('$label: unavailable (${e.toString()})');
        return <T>[];
      }
    }

    final foodFuture = loadOrCache<FoodPlace>(
      'Food',
      () => _food.findNearby(latitude: widget.latitude, longitude: widget.longitude),
      () => _offline.readJson<List<FoodPlace>>(
        'food',
        (value) => (value as List)
            .map((item) => FoodPlace.fromJson((item as Map).cast<String, dynamic>()))
            .toList(),
      ),
      (value) => food = value,
    );
    final restroomFuture = loadOrCache<RestroomPlace>(
      'Restrooms',
      () => _restrooms.findNearby(latitude: widget.latitude, longitude: widget.longitude),
      () => _offline.readJson<List<RestroomPlace>>(
        'restrooms',
        (value) => (value as List)
            .map((item) => RestroomPlace.fromJson((item as Map).cast<String, dynamic>()))
            .toList(),
      ),
      (value) => restrooms = value,
    );
    final photoFuture = loadOrCache<PhotoSpot>(
      'Photo spots',
      () => _photos.findNearby(latitude: widget.latitude, longitude: widget.longitude),
      () => _offline.readJson<List<PhotoSpot>>(
        'photos',
        (value) => (value as List)
            .map((item) => PhotoSpot.fromJson((item as Map).cast<String, dynamic>()))
            .toList(),
      ),
      (value) => photos = value,
    );
    final transitFuture = loadOrCache<TransitStop>(
      'Transport',
      () => _transport.findNearby(latitude: widget.latitude, longitude: widget.longitude),
      () => _offline.readJson<List<TransitStop>>(
        'transit',
        (value) => (value as List)
            .map((item) => TransitStop.fromJson((item as Map).cast<String, dynamic>()))
            .toList(),
      ),
      (value) => transit = value,
    );

    await Future.wait([foodFuture, restroomFuture, photoFuture, transitFuture]);
    if (!mounted) return;

    lastUpdated = DateTime.now();
    try {
      await Future.wait([
        _offline.saveJson('food', food.map((p) => p.toJson()).toList()),
        _offline.saveJson('restrooms', restrooms.map((p) => p.toJson()).toList()),
        _offline.saveJson('photos', photos.map((p) => p.toJson()).toList()),
        _offline.saveJson('transit', transit.map((p) => p.toJson()).toList()),
        _offline.saveJson('discovery_last_updated', {
          'timestamp': lastUpdated!.toIso8601String(),
          'latitude': widget.latitude,
          'longitude': widget.longitude,
        }),
      ]);
    } catch (_) {
      // Discovery remains usable even if local cache storage is unavailable.
    }

    if (mounted) {
      setState(() {
        error = failures.isEmpty ? null : failures.join('\n');
        loading = false;
      });
    }
  }

  Future<void> _openMap(double lat, double lon, String label) async {
    final uri = Uri.parse(
      'https://www.openstreetmap.org/?mlat=$lat&mlon=$lon#map=18/$lat/$lon',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open map for $label')),
      );
    }
  }

  Future<void> _openLink(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the information page.')),
      );
    }
  }

  Widget _sectionTitle(IconData icon, String title, int count) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 7),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFF2563EB)),
            const SizedBox(width: 9),
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            Text('$count found',
                style: const TextStyle(color: Colors.black54, fontSize: 12)),
          ],
        ),
      );

  Widget _placeTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required double lat,
    required double lon,
  }) => Card(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: const Color(0xFFEAF1FF),
            child: Icon(icon, color: const Color(0xFF2563EB)),
          ),
          title: Text(title,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(subtitle),
          trailing: IconButton(
            tooltip: 'Open location in OpenStreetMap',
            onPressed: () => _openMap(lat, lon, title),
            icon: const Icon(Icons.directions_outlined),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFEAF0F8),
        appBar: AppBar(
          title: const Text('NYC discovery'),
          actions: [
            IconButton(
              tooltip: 'Refresh nearby discoveries',
              onPressed: loading ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Card(
                margin: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Nearby services',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 5),
                      const Text(
                        'Food, public restrooms, photo-friendly places and mapped transit stops near your selected starting point.',
                      ),
                      const SizedBox(height: 8),
                      Text(
                        lastUpdated == null
                            ? 'OpenStreetMap data · Internet required to search'
                            : 'Updated ${TimeOfDay.fromDateTime(lastUpdated!).format(context)} · Internet required to refresh',
                        style: const TextStyle(
                            color: Colors.black54, fontSize: 12),
                      ),
                      if (loading) ...[
                        const SizedBox(height: 12),
                        const LinearProgressIndicator(),
                      ],
                      if (error != null) ...[
                        const SizedBox(height: 10),
                        Text(error!, style: const TextStyle(color: Colors.red)),
                      ],
                    ],
                  ),
                ),
              ),
              _sectionTitle(Icons.restaurant, 'Food discovery', food.length),
              if (food.isEmpty && !loading)
                const _EmptyHint('No mapped food places found nearby.')
              else
                ...food.take(30).map((p) => _placeTile(
                      title: p.name,
                      subtitle: [p.cuisine, p.category, p.openingHours]
                          .where((v) => v != null && v!.trim().isNotEmpty)
                          .join(' · '),
                      icon: Icons.restaurant,
                      lat: p.latitude,
                      lon: p.longitude,
                    )),
              _sectionTitle(Icons.wc, 'Nearby public restrooms', restrooms.length),
              if (restrooms.isEmpty && !loading)
                const _EmptyHint('No public restrooms are currently mapped in OpenStreetMap near this starting point. This does not mean none exist.')
              else
                ...restrooms.take(30).map((p) => _placeTile(
                      title: p.name,
                      subtitle: [
                        if (p.access != null) 'Access: ${p.access}',
                        if (p.fee != null) 'Fee: ${p.fee}',
                        if (p.openingHours != null) p.openingHours!,
                      ].join(' · '),
                      icon: Icons.wc,
                      lat: p.latitude,
                      lon: p.longitude,
                    )),
              _sectionTitle(Icons.camera_alt_outlined, 'Photo spots', photos.length),
              if (photos.isEmpty && !loading)
                const _EmptyHint('No photo spots are currently mapped in OpenStreetMap near this starting point.')
              else
                ...photos.take(30).map((p) => _placeTile(
                      title: p.name,
                      subtitle: '${p.type} · ${_photos.suggestedPhotoTime(spotType: p.type)}',
                      icon: Icons.camera_alt_outlined,
                      lat: p.latitude,
                      lon: p.longitude,
                    )),
              _sectionTitle(Icons.train_outlined, 'Public transport', transit.length),
              if (transit.isEmpty && !loading)
                const _EmptyHint('No mapped transit stops found nearby.')
              else
                ...transit.take(30).map((p) => _placeTile(
                      title: p.name,
                      subtitle: '${p.kind}${p.operatorName == null ? '' : ' · ${p.operatorName}'}',
                      icon: Icons.train_outlined,
                      lat: p.latitude,
                      lon: p.longitude,
                    )),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 20, 16, 8),
                child: Text('Official public-transport information',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              ...TransportService.officialLinks.entries.map(
                (entry) => Card(
                  margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                  child: ListTile(
                    leading: const Icon(Icons.open_in_new,
                        color: Color(0xFF2563EB)),
                    title: Text(entry.key),
                    subtitle: const Text('Official service information; live arrivals may require the operator website or app.'),
                    onTap: () => _openLink(entry.value),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Data and limitations: discovery uses OpenStreetMap contributors and requires internet. Opening hours, restroom access and transit details may be incomplete or out of date. Transit stop discovery is not live arrival or fare data. Offline map tiles and offline routing are not provided by this screen.',
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      );
}

class _EmptyHint extends StatelessWidget {
  final String text;
  const _EmptyHint(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 5, 18, 8),
        child: Text(text, style: const TextStyle(color: Colors.black54)),
      );
}
