import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'services/food_service.dart';
import 'services/offline_service.dart';
import 'services/photo_spot_service.dart';
import 'services/restroom_service.dart';
import 'services/transport_service.dart';

/// Nearby discovery is always relative to the currently selected attraction.
class DiscoveryServicesPage extends StatefulWidget {
  final double latitude;
  final double longitude;
  final String originName;

  const DiscoveryServicesPage({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.originName,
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
  String? statusMessage;
  DateTime? lastUpdated;

  String get _cacheSuffix =>
      '${widget.latitude.toStringAsFixed(2)}_${widget.longitude.toStringAsFixed(2)}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant DiscoveryServicesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude ||
        oldWidget.originName != widget.originName) {
      _load();
    }
  }

  double _distanceKm(double lat, double lon) {
    const earthRadiusKm = 6371.0;
    final dLat = _radians(lat - widget.latitude);
    final dLon = _radians(lon - widget.longitude);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_radians(widget.latitude)) *
            math.cos(_radians(lat)) *
            math.sin(dLon / 2) * math.sin(dLon / 2);
    return earthRadiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  double _radians(double degrees) => degrees * math.pi / 180;

  String _distanceLabel(double lat, double lon) {
    final miles = _distanceKm(lat, lon) * 0.621371;
    return miles < 0.1 ? '${(miles * 5280).round()} ft away' : '${miles.toStringAsFixed(1)} mi away';
  }

  String _locationLabel(String? address, double lat, double lon) {
    if (address != null && address.trim().isNotEmpty) return address.trim();
    return 'Exact map pin · ${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}';
  }

  Future<void> _load() async {
    if (!mounted || loading) return;
    setState(() {
      loading = true;
      statusMessage = null;
    });

    final failures = <String>[];
    // Query one public Overpass service at a time to reduce HTTP 429 rate limits.
    try {
      final result = await _food.findNearby(latitude: widget.latitude, longitude: widget.longitude);
      food = result..sort((a, b) => _distanceKm(a.latitude, a.longitude).compareTo(_distanceKm(b.latitude, b.longitude)));
      await _offline.saveJson('food_$_cacheSuffix', food.map((p) => p.toJson()).toList());
    } catch (e) {
      failures.add('Food: $e');
      await _loadFoodCache();
    }
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    try {
      final result = await _restrooms.findNearby(latitude: widget.latitude, longitude: widget.longitude);
      restrooms = result..sort((a, b) => _distanceKm(a.latitude, a.longitude).compareTo(_distanceKm(b.latitude, b.longitude)));
      await _offline.saveJson('restrooms_$_cacheSuffix', restrooms.map((p) => p.toJson()).toList());
    } catch (e) {
      failures.add('Restrooms: $e');
      await _loadRestroomCache();
    }
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    try {
      final result = await _photos.findNearby(latitude: widget.latitude, longitude: widget.longitude);
      photos = result..sort((a, b) => _distanceKm(a.latitude, a.longitude).compareTo(_distanceKm(b.latitude, b.longitude)));
      await _offline.saveJson('photos_$_cacheSuffix', photos.map((p) => p.toJson()).toList());
    } catch (e) {
      failures.add('Photo spots: $e');
      await _loadPhotoCache();
    }
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    try {
      final result = await _transport.findNearby(latitude: widget.latitude, longitude: widget.longitude);
      transit = result..sort((a, b) => _distanceKm(a.latitude, a.longitude).compareTo(_distanceKm(b.latitude, b.longitude)));
      await _offline.saveJson('transit_$_cacheSuffix', transit.map((p) => p.toJson()).toList());
    } catch (e) {
      failures.add('Transport: $e');
      await _loadTransitCache();
    }

    if (!mounted) return;
    setState(() {
      lastUpdated = DateTime.now();
      final rateLimited = failures.any((failure) => failure.contains('429'));
      statusMessage = failures.isEmpty
          ? null
          : rateLimited
              ? 'OpenStreetMap is temporarily rate-limiting nearby searches (HTTP 429). Saved results are shown where available. Please wait a little before refreshing; zero results here does not mean there are no nearby places.'
              : 'Some nearby searches could not refresh. Saved results are shown where available. ${failures.join(' · ')}';
      loading = false;
    });
  }

  Future<void> _loadFoodCache() async {
    final cached = await _offline.readJson<List<FoodPlace>>('food_$_cacheSuffix', (v) => (v as List).map((e) => FoodPlace.fromJson((e as Map).cast<String, dynamic>())).toList());
    if (cached != null) food = cached;
  }

  Future<void> _loadRestroomCache() async {
    final cached = await _offline.readJson<List<RestroomPlace>>('restrooms_$_cacheSuffix', (v) => (v as List).map((e) => RestroomPlace.fromJson((e as Map).cast<String, dynamic>())).toList());
    if (cached != null) restrooms = cached;
  }

  Future<void> _loadPhotoCache() async {
    final cached = await _offline.readJson<List<PhotoSpot>>('photos_$_cacheSuffix', (v) => (v as List).map((e) => PhotoSpot.fromJson((e as Map).cast<String, dynamic>())).toList());
    if (cached != null) photos = cached;
  }

  Future<void> _loadTransitCache() async {
    final cached = await _offline.readJson<List<TransitStop>>('transit_$_cacheSuffix', (v) => (v as List).map((e) => TransitStop.fromJson((e as Map).cast<String, dynamic>())).toList());
    if (cached != null) transit = cached;
  }

  Future<void> _openDirections(double lat, double lon, String label, {bool transitMode = false}) async {
    final origin = '${widget.latitude},${widget.longitude}';
    final destination = '$lat,$lon';
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1&origin=$origin&destination=$destination&travelmode=${transitMode ? 'transit' : 'walking'}');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not open directions to $label')));
    }
  }

  Future<void> _openLink(String url) async {
    if (!await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open the information page.')));
    }
  }

  Widget _sectionTitle(IconData icon, String title, int count) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 7),
        child: Row(children: [
          Icon(icon, color: const Color(0xFF2563EB)),
          const SizedBox(width: 9),
          Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          Text('$count found', style: const TextStyle(color: Colors.black54, fontSize: 12)),
        ]),
      );

  Widget _placeTile({
    required String title,
    required String location,
    required String detail,
    required IconData icon,
    required double lat,
    required double lon,
    bool transitMode = false,
  }) => Card(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          leading: CircleAvatar(backgroundColor: const Color(0xFFEAF1FF), child: Icon(icon, color: const Color(0xFF2563EB))),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(location),
              const SizedBox(height: 3),
              Text(_distanceLabel(lat, lon), style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF2563EB))),
              if (detail.trim().isNotEmpty) ...[const SizedBox(height: 3), Text(detail)],
            ]),
          ),
          trailing: IconButton(
            tooltip: transitMode ? 'Directions to this transit stop' : 'Walking directions from ${widget.originName}',
            onPressed: () => _openDirections(lat, lon, title, transitMode: transitMode),
            icon: const Icon(Icons.directions_outlined),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFEAF0F8),
        appBar: AppBar(
          title: const Text('NYC discovery'),
          actions: [IconButton(tooltip: 'Refresh nearby discoveries', onPressed: loading ? null : _load, icon: const Icon(Icons.refresh))],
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
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Your selected starting point', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 5),
                    Text(widget.originName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    Text('${widget.latitude.toStringAsFixed(5)}, ${widget.longitude.toStringAsFixed(5)}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
                    const SizedBox(height: 8),
                    const Text('Nearby results are sorted by straight-line distance from this point. Tap the direction icon for a route.'),
                    const SizedBox(height: 8),
                    Text(lastUpdated == null ? 'OpenStreetMap data · Internet required to refresh' : 'Checked ${TimeOfDay.fromDateTime(lastUpdated!).format(context)}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
                    if (loading) ...[const SizedBox(height: 10), const LinearProgressIndicator()],
                    if (statusMessage != null) ...[const SizedBox(height: 8), Text(statusMessage!, style: const TextStyle(color: Colors.deepOrange, fontSize: 12))],
                  ]),
                ),
              ),
              _sectionTitle(Icons.restaurant, 'Named food places', food.length),
              if (food.isEmpty && !loading) _EmptyHint(statusMessage?.contains('429') == true ? 'Food search is temporarily unavailable because the map-data service is rate-limiting requests. Please retry later.' : 'No named restaurants, cafes, fast-food outlets or bakeries were mapped near this starting point.')
              else ...food.take(30).map((p) => _placeTile(title: p.name, location: _locationLabel(p.address, p.latitude, p.longitude), detail: [p.category, p.cuisine, p.openingHours].where((v) => v != null && v!.trim().isNotEmpty).join(' · '), icon: Icons.restaurant, lat: p.latitude, lon: p.longitude)),
              _sectionTitle(Icons.wc, 'Public restrooms', restrooms.length),
              if (restrooms.isEmpty && !loading) _EmptyHint(statusMessage?.contains('429') == true ? 'Restroom search is temporarily unavailable because the map-data service is rate-limiting requests. Please retry later.' : 'No public-access toilets with useful mapped location details were found nearby.')
              else ...restrooms.take(30).map((p) => _placeTile(title: p.name, location: _locationLabel(p.address, p.latitude, p.longitude), detail: [if (p.access != null) 'Access: ${p.access}', if (p.fee != null) 'Fee: ${p.fee}', if (p.openingHours != null) 'Hours: ${p.openingHours}'].join(' · '), icon: Icons.wc, lat: p.latitude, lon: p.longitude)),
              _sectionTitle(Icons.camera_alt_outlined, 'Named photo viewpoints', photos.length),
              if (photos.isEmpty && !loading) _EmptyHint(statusMessage?.contains('429') == true ? 'Photo-viewpoint search is temporarily unavailable because the map-data service is rate-limiting requests. Please retry later.' : 'No named OpenStreetMap viewpoints were found nearby. Ordinary parks and towers are intentionally excluded.')
              else ...photos.take(30).map((p) => _placeTile(title: p.name, location: _locationLabel(p.address, p.latitude, p.longitude), detail: _photos.suggestedPhotoTime(spotType: p.type), icon: Icons.camera_alt_outlined, lat: p.latitude, lon: p.longitude)),
              _sectionTitle(Icons.train_outlined, 'Named bus and train stops', transit.length),
              if (transit.isEmpty && !loading) _EmptyHint(statusMessage?.contains('429') == true ? 'Bus and train-stop search is temporarily unavailable because the map-data service is rate-limiting requests. Please retry later.' : 'No named bus stops or train/subway stations were mapped nearby. Unnamed platforms and number-only references are hidden.')
              else ...transit.take(30).map((p) => _placeTile(title: p.name, location: _locationLabel(p.address, p.latitude, p.longitude), detail: [p.kind, p.operatorName, if (p.routeRefs != null && p.routeRefs!.trim().isNotEmpty) 'Routes: ${p.routeRefs}'].join(' · '), icon: p.kind == 'Bus stop' ? Icons.directions_bus_outlined : Icons.train_outlined, lat: p.latitude, lon: p.longitude, transitMode: true)),
              const Padding(padding: EdgeInsets.fromLTRB(16, 20, 16, 8), child: Text('Official public-transport information', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
              ...TransportService.officialLinks.entries.map((entry) => Card(margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 3), child: ListTile(leading: const Icon(Icons.open_in_new, color: Color(0xFF2563EB)), title: Text(entry.key), subtitle: const Text('Official operator information. Check the operator for current routes, fares and service changes.'), onTap: () => _openLink(entry.value)))),
              const Padding(padding: EdgeInsets.all(16), child: Text('Distance shown is approximate straight-line distance, not walking distance. Directions open Google Maps using the selected starting point. OpenStreetMap details may be incomplete or out of date; public access and opening status are not guaranteed.', style: TextStyle(color: Colors.black54, fontSize: 12))),
            ],
          ),
        ),
      );
}

class _EmptyHint extends StatelessWidget {
  final String text;
  const _EmptyHint(this.text);
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(18, 5, 18, 8), child: Text(text, style: const TextStyle(color: Colors.black54)));
}
