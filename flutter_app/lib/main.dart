import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() => runApp(const KarthikNycApp());

class Place {
  final String id, name, borough, category, description;
  final double lat, lng;
  const Place({required this.id, required this.name, required this.borough, required this.category, required this.lat, required this.lng, required this.description});
  factory Place.fromJson(Map<String,dynamic> j) => Place(id:j['id'],name:j['name'],borough:j['borough'],category:j['category'],lat:(j['lat'] as num).toDouble(),lng:(j['lng'] as num).toDouble(),description:j['description']);
}

class KarthikNycApp extends StatelessWidget {
  const KarthikNycApp({super.key});
  @override Widget build(BuildContext context) => MaterialApp(
    title:'Karthik NYC Tour', debugShowCheckedModeBanner:false,
    theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff176b58)),useMaterial3:true),
    home:const TourHome(),
  );
}

class TourHome extends StatefulWidget {
  const TourHome({super.key});
  @override State<TourHome> createState()=>_TourHomeState();
}
class _TourHomeState extends State<TourHome> {
  GoogleMapController? map;
  List<Place> places=[];
  Position? position;
  String category='All', query='', weather='Weather is loading…';
  final Set<String> saved={}, visited={};
  bool loading=true, mapMode=false;
  static const fallback=LatLng(40.758,-73.9855);

  @override void initState(){super.initState(); _init();}
  Future<void> _init() async {
    final raw=await rootBundle.loadString('assets/places.json');
    places=(jsonDecode(raw) as List).map((e)=>Place.fromJson(e)).toList();
    final prefs=await SharedPreferences.getInstance();
    saved.addAll(prefs.getStringList('saved')??[]);
    visited.addAll(prefs.getStringList('visited')??[]);
    await _locate(silent:true);
    if(mounted)setState(()=>loading=false);
    _loadWeather();
  }
  Future<void> _locate({bool silent=false}) async {
    try{
      if(!await Geolocator.isLocationServiceEnabled()) throw Exception('Turn on location services.');
      var p=await Geolocator.checkPermission();
      if(p==LocationPermission.denied)p=await Geolocator.requestPermission();
      if(p==LocationPermission.denied||p==LocationPermission.deniedForever)throw Exception('Location permission was not granted.');
      position=await Geolocator.getCurrentPosition();
      if(mounted)setState((){});
      _loadWeather();
    }catch(e){if(!silent&&mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}
  }
  Future<void> _loadWeather() async {
    final lat=position?.latitude??fallback.latitude, lng=position?.longitude??fallback.longitude;
    try{
      final uri=Uri.parse('https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lng&current=temperature_2m,apparent_temperature,precipitation,wind_speed_10m,weather_code&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max&forecast_days=1&timezone=auto');
      final r=await http.get(uri).timeout(const Duration(seconds:12));
      if(r.statusCode==200){
        final j=jsonDecode(r.body), c=j['current'], d=j['daily'];
        weather='${c['temperature_2m']}°C (feels ${c['apparent_temperature']}°C) · Wind ${c['wind_speed_10m']} km/h · Rain chance ${d['precipitation_probability_max'][0]}% · High ${d['temperature_2m_max'][0]}° / Low ${d['temperature_2m_min'][0]}°';
      }else{weather='Weather currently unavailable.';}
    }catch(_){weather='Weather unavailable offline.';}
    if(mounted)setState((){});
  }
  double _distance(Place p){
    if(position==null)return 99999;
    return Geolocator.distanceBetween(position!.latitude,position!.longitude,p.lat,p.lng)/1609.344;
  }
  List<Place> get filtered {
    final list=places.where((p)=>(category=='All'||p.category==category)&&(query.isEmpty||'${p.name} ${p.borough} ${p.category}'.toLowerCase().contains(query.toLowerCase()))).toList();
    if(position!=null)list.sort((a,b)=>_distance(a).compareTo(_distance(b)));
    return list;
  }
  Future<void> _persist() async {final p=await SharedPreferences.getInstance();await p.setStringList('saved',saved.toList());await p.setStringList('visited',visited.toList());}
  Future<void> _toggle(Set<String> set,String id) async {setState(()=>set.contains(id)?set.remove(id):set.add(id));await _persist();}
  Future<void> _open(String url) async {final u=Uri.parse(url);if(!await launchUrl(u,mode:LaunchMode.externalApplication)&&mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not open the link.')));}
  void _walking(Place p){final o=position==null?'': '${position!.latitude},${position!.longitude}/';_open('https://www.google.com/maps/dir/?api=1&origin=$o&destination=${p.lat},${p.lng}&travelmode=walking');}
  void _food(){final o=position==null?'New York City':'${position!.latitude},${position!.longitude}';_open('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('bakeries street food restaurants near $o')}');}
  Set<Marker> get markers=>filtered.take(100).map((p)=>Marker(markerId:MarkerId(p.id),position:LatLng(p.lat,p.lng),infoWindow:InfoWindow(title:p.name,snippet:p.category),onTap:()=>_details(p))).toSet();
  void _details(Place p)=>showModalBottomSheet(context:context,showDragHandle:true,builder:(ctx)=>Padding(padding:const EdgeInsets.all(20),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(p.name,style:Theme.of(ctx).textTheme.titleLarge),Text('${p.borough} · ${p.category}'),const SizedBox(height:8),Text(p.description),
    const SizedBox(height:8),if(position!=null)Text('Approx. straight-line distance: ${_distance(p).toStringAsFixed(1)} miles (not walking-route distance).'),
    Wrap(spacing:8,children:[OutlinedButton.icon(onPressed:(){Navigator.pop(ctx);_walking(p);},icon:const Icon(Icons.directions_walk),label:const Text('Walking directions')),IconButton(onPressed:()=>_toggle(saved,p.id),icon:Icon(saved.contains(p.id)?Icons.bookmark:Icons.bookmark_border)),IconButton(onPressed:()=>_toggle(visited,p.id),icon:Icon(visited.contains(p.id)?Icons.check_circle:Icons.check_circle_outline))])
  ])));
  @override Widget build(BuildContext context){
    final items=filtered;
    return Scaffold(appBar:AppBar(title:const Text('Karthik NYC Tour'),actions:[
      IconButton(tooltip:'My location',onPressed:()=>_locate(),icon:const Icon(Icons.my_location)),
      IconButton(tooltip:'Map or list',onPressed:()=>setState(()=>mapMode=!mapMode),icon:Icon(mapMode?Icons.list:Icons.map)),
    ]),body:loading?const Center(child:CircularProgressIndicator()):Column(children:[
      Card(margin:const EdgeInsets.fromLTRB(12,8,12,4),child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[const Icon(Icons.cloud_outlined),const SizedBox(width:8),Expanded(child:Text(weather,style:const TextStyle(fontSize:12))),IconButton(onPressed:_loadWeather,icon:const Icon(Icons.refresh))]))),
      Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:6),child:TextField(decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search attractions, boroughs…',border:OutlineInputBorder()),onChanged:(v)=>setState(()=>query=v))),
      SizedBox(height:44,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:8),children:['All',...places.map((p)=>p.category).toSet()].map((c)=>Padding(padding:const EdgeInsets.symmetric(horizontal:4),child:ChoiceChip(label:Text(c),selected:category==c,onSelected:(_)=>setState(()=>category=c)))).toList())),
      Padding(padding:const EdgeInsets.symmetric(horizontal:14,vertical:4),child:Row(children:[Expanded(child:Text('${items.length} places · no result-count cap',style:const TextStyle(fontWeight:FontWeight.w600))),TextButton.icon(onPressed:_food,icon:const Icon(Icons.restaurant),label:const Text('Food & bakeries'))])),
      Expanded(child:mapMode?GoogleMap(initialCameraPosition:CameraPosition(target:position==null?fallback:LatLng(position!.latitude,position!.longitude),zoom:12),myLocationEnabled:position!=null,myLocationButtonEnabled:true,markers:markers,onMapCreated:(c)=>map=c):ListView.builder(itemCount:items.length,itemBuilder:(ctx,i){
        final p=items[i]; final d=_distance(p);
        return Card(margin:const EdgeInsets.symmetric(horizontal:10,vertical:4),child:ListTile(onTap:()=>_details(p),leading:CircleAvatar(child:Text('${i+1}')),title:Text(p.name),subtitle:Text('${p.borough} · ${p.category}${position==null?'':' · ${d.toStringAsFixed(1)} mi straight-line'}'),trailing:Wrap(spacing:0,children:[IconButton(onPressed:()=>_toggle(saved,p.id),icon:Icon(saved.contains(p.id)?Icons.bookmark:Icons.bookmark_border)),IconButton(onPressed:()=>_walking(p),icon:const Icon(Icons.directions_walk))])));
      })),
    ]),bottomNavigationBar:NavigationBar(selectedIndex:0,onDestinationSelected:(i){if(i==1){setState(()=>category='All');query='';}else if(i==2){showModalBottomSheet(context:context,builder:(_)=>ListView(children:[ListTile(title:const Text('Saved places'),subtitle:Text('${saved.length} saved')), ...places.where((p)=>saved.contains(p.id)).map((p)=>ListTile(title:Text(p.name),onTap:()=>_details(p)))]));}else if(i==3){showModalBottomSheet(context:context,builder:(_)=>ListView(children:[ListTile(title:const Text('Visited places'),subtitle:Text('${visited.length} visited')),...places.where((p)=>visited.contains(p.id)).map((p)=>ListTile(title:Text(p.name)))]));}},destinations:const [NavigationDestination(icon:Icon(Icons.explore),label:'Explore'),NavigationDestination(icon:Icon(Icons.place),label:'Places'),NavigationDestination(icon:Icon(Icons.bookmark),label:'Saved'),NavigationDestination(icon:Icon(Icons.check_circle),label:'Visited')]));
  }
}
