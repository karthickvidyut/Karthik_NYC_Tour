import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'main.dart';

const _navy = Color(0xff071a3d);
const _blue = Color(0xff176ee8);
const _ink = Color(0xff10213e);

double milesBetween(Place a, Place b) {
  const r = 3958.8;
  final p1 = a.lat * math.pi / 180, p2 = b.lat * math.pi / 180;
  final dp = (b.lat - a.lat) * math.pi / 180, dl = (b.lng - a.lng) * math.pi / 180;
  final h = math.pow(math.sin(dp / 2), 2) + math.cos(p1) * math.cos(p2) * math.pow(math.sin(dl / 2), 2);
  return 2 * r * math.asin(math.sqrt(h));
}
double _legMiles(Place a, Place b) => milesBetween(a, b) * 1.25;
int _legMinutes(Place a, Place b) => math.max(1, (_legMiles(a, b) / 3 * 60).round()).toInt();
Future<void> _openWalk(Place a, Place b) async {
  final u = Uri.parse('https://www.google.com/maps/dir/?api=1&origin=${a.lat},${a.lng}&destination=${b.lat},${b.lng}&travelmode=walking');
  await launchUrl(u, mode: LaunchMode.externalApplication);
}

class NycLogo extends StatelessWidget {
  final double size;
  const NycLogo({super.key, this.size = 52});
  @override Widget build(BuildContext context) => Container(
    width: size, height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * .23),
      gradient: const LinearGradient(colors: [Color(0xff176ee8), Color(0xff06183b)], begin: Alignment.topLeft, end: Alignment.bottomRight),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 3))],
    ),
    child: Stack(alignment: Alignment.center, children: [
      Icon(Icons.location_city, size: size * .64, color: Colors.white),
      Positioned(right: size * .08, bottom: size * .07, child: Icon(Icons.location_on, size: size * .32, color: const Color(0xffffca46))),
    ]),
  );
}

class HomeDashboard extends StatelessWidget {
  final List<Place> places;
  final int savedCount, visitedCount;
  final ValueChanged<int> onTab;
  const HomeDashboard({super.key, required this.places, required this.savedCount, required this.visitedCount, required this.onTab});
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: _navy,
    body: SafeArea(child: CustomScrollView(slivers: [
      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
        child: Row(children: [
          const NycLogo(size: 54), const SizedBox(width: 12),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Karthik NYC Tour', style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800)),
            Text('Your personal New York travel companion', style: TextStyle(color: Color(0xffb8c9e9), fontSize: 12)),
          ])),
          IconButton(onPressed: () => onTab(3), icon: const Icon(Icons.smart_toy, color: Colors.white)),
        ]),
      )),
      SliverToBoxAdapter(child: Container(
        height: 150, margin: const EdgeInsets.fromLTRB(16, 4, 16, 18), padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), gradient: const LinearGradient(colors: [Color(0xff155bb7), Color(0xff071a3d)]), border: Border.all(color: const Color(0xff427fc9))),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('EXPLORE NEW YORK CITY', style: TextStyle(color: Color(0xffffd166), fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          SizedBox(height: 8), Text('Plan · Discover · Walk', style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800)),
          SizedBox(height: 6), Text('Find nearby attractions and connect them into one walking tour.', style: TextStyle(color: Color(0xffd9e7ff), fontSize: 12)),
        ]),
      )),
      SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 16), sliver: SliverGrid.count(
        crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.55,
        children: [
          _HomeTile(icon: Icons.radar, title: 'Nearby Attractions', sub: 'Within 2 miles', color: const Color(0xffe5f0ff), onTap: () => onTab(1)),
          _HomeTile(icon: Icons.route, title: 'Smart Walking Tour', sub: 'Connected route', color: const Color(0xffe7eaff), onTap: () => onTab(2)),
          _HomeTile(icon: Icons.smart_toy, title: 'Offline AI Assistant', sub: 'Ask by text or voice', color: const Color(0xffe2f4ff), onTap: () => onTab(3)),
          _HomeTile(icon: Icons.restaurant, title: 'Food & Bakeries', sub: 'Stops near attractions', color: const Color(0xffffeee3), onTap: () => onTab(1)),
          _HomeTile(icon: Icons.map, title: 'NYC Places', sub: '${places.length} offline places', color: const Color(0xffe5f6ee), onTap: () => onTab(1)),
          _HomeTile(icon: Icons.bookmark, title: 'Saved & Visited', sub: '$savedCount saved · $visitedCount visited', color: const Color(0xfffff3d8), onTap: () => onTab(4)),
        ],
      )),
      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('POPULAR STARTING POINTS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1)),
          const SizedBox(height: 10),
          for (final n in ['Port Authority Bus Terminal', 'Grand Central Terminal', 'Times Square', '9/11 Memorial & Museum', 'Statue of Liberty'])
            Card(color: const Color(0xff102a52), child: ListTile(
              dense: true, leading: const Icon(Icons.place, color: Color(0xffffc857)),
              title: Text(n, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white70), onTap: () => onTab(1),
            )),
        ]),
      )),
    ])),
  );
}

class _HomeTile extends StatelessWidget {
  final IconData icon; final String title, sub; final Color color; final VoidCallback onTap;
  const _HomeTile({required this.icon, required this.title, required this.sub, required this.color, required this.onTap});
  @override Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(18), onTap: onTap,
    child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: const Color(0xff0755b6), size: 27), const SizedBox(height: 7),
        Text(title, style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 13)),
        Text(sub, style: const TextStyle(color: Color(0xff51647e), fontSize: 10)),
      ])),
  );
}

class NearbyFinderPage extends StatefulWidget {
  final List<Place> places; final Set<String> saved; final Future<void> Function(Place) onSave;
  const NearbyFinderPage({super.key, required this.places, required this.saved, required this.onSave});
  @override State<NearbyFinderPage> createState() => _NearbyFinderPageState();
}
class _NearbyFinderPageState extends State<NearbyFinderPage> {
  late Place start; bool mapMode = false, showFood = true;
  final Set<String> selected = {};
  bool selectionMode = false;
  @override void initState() {
    super.initState();
    start = widget.places.firstWhere((p) => p.name == 'Port Authority Bus Terminal', orElse: () => widget.places.firstWhere((p) => p.name == 'Times Square', orElse: () => widget.places.first));
  }
  List<Place> get nearby {
    final pool = widget.places.where((p) => p.id != start.id && milesBetween(start, p) <= 2).toList();
    final ordered = <Place>[]; var current = start;
    while (pool.isNotEmpty) { pool.sort((a, b) => milesBetween(current, a).compareTo(milesBetween(current, b))); current = pool.removeAt(0); ordered.add(current); }
    return ordered;
  }
  List<Place> get foodStops => nearby.where((p) => p.category.toLowerCase().contains('food') || ['Chelsea Market','Chinatown','Little Italy','Stone Street','Union Square'].contains(p.name)).toList();
  List<Place> get tourStops => selectionMode ? nearby.where((p) => selected.contains(p.id)).toList() : nearby;

  @override Widget build(BuildContext context) {
    final list = nearby; final all = <Place>[start, ...tourStops]; double total = 0;
    for (var i=1;i<all.length;i++) { total += _legMiles(all[i-1],all[i]); }
    final totalMin = (total / 3 * 60).round();
    return Scaffold(
      appBar: AppBar(title: const Text('Nearby attractions'), actions: [IconButton(onPressed: () => setState(() => mapMode = !mapMode), icon: Icon(mapMode ? Icons.list : Icons.map))]),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(14,12,14,8), child: DropdownButtonFormField<String>(
          value: start.id, isExpanded: true,
          decoration: const InputDecoration(labelText: 'Choose your starting location', prefixIcon: Icon(Icons.place), border: OutlineInputBorder()),
          items: widget.places.map((p) => DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis))).toList(),
          onChanged: (id) { if (id != null) setState(() { start = widget.places.firstWhere((p) => p.id == id); selected.clear(); selectionMode = false; }); },
        )),
        Padding(padding: const EdgeInsets.symmetric(horizontal:14,vertical:4), child: Row(children: [
          const Icon(Icons.radar,color:_blue), const SizedBox(width:6), const Expanded(child: Text('Search radius: 2 miles · Walking',style:TextStyle(fontWeight:FontWeight.w700))),
          Text('${list.length} places',style:const TextStyle(color:_blue,fontWeight:FontWeight.bold)),
        ])),
        Card(margin:const EdgeInsets.fromLTRB(12,5,12,8),child:Padding(padding:const EdgeInsets.all(10),child:Row(children:[
          const Icon(Icons.directions_walk,color:_blue),const SizedBox(width:8),
          Expanded(child:Text('${total.toStringAsFixed(1)} estimated route miles · about $totalMin min · ${tourStops.length} stops')),
        ]))),
        Expanded(child: mapMode ? GoogleMap(
          initialCameraPosition: CameraPosition(target:LatLng(start.lat,start.lng),zoom:14),
          markers: {for(var i=0;i<all.length;i++) Marker(markerId:MarkerId(all[i].id),position:LatLng(all[i].lat,all[i].lng),infoWindow:InfoWindow(title:i==0?'START · ${all[i].name}':'$i. ${all[i].name}'))},
          polylines: {if(all.length>1) Polyline(polylineId:const PolylineId('tour-line'),points:all.map((p)=>LatLng(p.lat,p.lng)).toList(),color:_blue,width:5)},
        ) : ListView(padding:const EdgeInsets.fromLTRB(12,0,12,14),children:[
          Card(child:ListTile(leading:const CircleAvatar(backgroundColor:_navy,child:Icon(Icons.flag,color:Colors.white)),title:Text(start.name,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:const Text('STARTING POINT'))),
          if (start.name == 'Statue of Liberty' || start.name == 'Ellis Island Museum') const Card(color: Color(0xfffff1d6), child: Padding(padding: EdgeInsets.all(12), child: Text('Ferry access required: nearby island locations are not connected by a normal walking path. Check ferry service before planning this leg.'))),
          for(var i=0;i<list.length;i++) _NearbyStopTile(number:i+1,place:list[i],previous:i==0?start:list[i-1],selected:!selectionMode || selected.contains(list[i].id),saved:widget.saved.contains(list[i].id),onSelect:(v)=>setState(() { if(!selectionMode){selected.addAll(nearby.map((p)=>p.id));selectionMode=true;} if(v){selected.add(list[i].id);}else{selected.remove(list[i].id);} }),onSave:()=>widget.onSave(list[i])),
          SwitchListTile(value:showFood,onChanged:(v)=>setState(()=>showFood=v),title:const Text('Food and bakery stops'),subtitle:const Text('Offline suggestions from the attraction list'),secondary:const Icon(Icons.restaurant)),
          if(showFood) for(final p in foodStops) ListTile(dense:true,leading:const Icon(Icons.restaurant_menu,color:Color(0xffc35a21)),title:Text(p.name),subtitle:Text('${milesBetween(start,p).toStringAsFixed(1)} mi straight-line from start'),trailing:const Icon(Icons.directions_walk),onTap:()=>_openWalk(start,p)),
          const Padding(padding:EdgeInsets.all(10),child:Text('Distance and time are offline estimates: straight-line distance × 1.25 at 3 mph. The connected map line is a visual connection, not a street path. Tap a walking icon for actual Google Maps pedestrian directions.',style:TextStyle(fontSize:11,color:Colors.black54))),
        ])),
      ]),
      floatingActionButton:FloatingActionButton.extended(onPressed:()=>setState(()=>mapMode=!mapMode),icon:Icon(mapMode?Icons.list:Icons.map),label:Text(mapMode?'Stop list':'Show connected map')),
    );
  }
}

class _NearbyStopTile extends StatelessWidget {
  final int number; final Place place, previous; final bool selected, saved; final ValueChanged<bool> onSelect; final VoidCallback onSave;
  const _NearbyStopTile({required this.number,required this.place,required this.previous,required this.selected,required this.saved,required this.onSelect,required this.onSave});
  @override Widget build(BuildContext context) {
    final mi=_legMiles(previous,place); final mins=_legMinutes(previous,place);
    return Column(children:[
      Padding(padding:const EdgeInsets.only(left:30,top:3,bottom:3),child:Row(children:[Container(width:3,height:24,color:_blue),const SizedBox(width:10),const Icon(Icons.directions_walk,size:16,color:_blue),const SizedBox(width:5),Text('${mi.toStringAsFixed(1)} mi · about $mins min walk',style:const TextStyle(color:_blue,fontSize:12,fontWeight:FontWeight.w700))])),
      Card(child:ListTile(
        leading:CircleAvatar(backgroundColor:const Color(0xffdceaff),foregroundColor:_blue,child:Text('$number')),
        title:Text(place.name,style:const TextStyle(fontWeight:FontWeight.w700)),subtitle:Text('${place.borough} · ${place.category}'),
        trailing:Wrap(spacing:0,children:[IconButton(onPressed:onSave,icon:Icon(saved?Icons.bookmark:Icons.bookmark_border,color:_blue)),Checkbox(value:selected,onChanged:(v)=>onSelect(v??false)),IconButton(onPressed:()=>_openWalk(previous,place),icon:const Icon(Icons.directions_walk))]),
      )),
    ]);
  }
}

class RoutePlanPage extends StatefulWidget {
  final List<Place> places; const RoutePlanPage({super.key,required this.places});
  @override State<RoutePlanPage> createState()=>_RoutePlanPageState();
}
class _RoutePlanPageState extends State<RoutePlanPage> {
  late Place start;
  @override void initState(){super.initState();start=widget.places.firstWhere((p)=>p.name=='Port Authority Bus Terminal',orElse:()=>widget.places.firstWhere((p)=>p.name=='Times Square',orElse:()=>widget.places.first));}
  List<Place> get route {
    final pool=widget.places.where((p)=>p.id!=start.id&&milesBetween(start,p)<=2).toList();final result=<Place>[start];var current=start;
    while(pool.isNotEmpty){pool.sort((a,b)=>milesBetween(current,a).compareTo(milesBetween(current,b)));current=pool.removeAt(0);result.add(current);}return result;
  }
  @override Widget build(BuildContext context){
    final stops=route;double total=0;var mins=0;for(var i=1;i<stops.length;i++){total+=_legMiles(stops[i-1],stops[i]);mins+=_legMinutes(stops[i-1],stops[i]);}
    return Scaffold(appBar:AppBar(title:const Text('Your walking route')),body:ListView(padding:const EdgeInsets.all(12),children:[
      DropdownButtonFormField<String>(value:start.id,isExpanded:true,decoration:const InputDecoration(labelText:'Tour starting point',border:OutlineInputBorder()),items:widget.places.map((p)=>DropdownMenuItem(value:p.id,child:Text(p.name,overflow:TextOverflow.ellipsis))).toList(),onChanged:(id){if(id!=null)setState(()=>start=widget.places.firstWhere((p)=>p.id==id));}),
      const SizedBox(height:10),Card(color:_navy,child:Padding(padding:const EdgeInsets.all(15),child:Row(mainAxisAlignment:MainAxisAlignment.spaceAround,children:[_Metric(value:'${total.toStringAsFixed(1)} mi',label:'TOTAL WALK'),_Metric(value:'$mins min',label:'EST. TIME'),_Metric(value:'${stops.length}',label:'STOPS')]))),
      const SizedBox(height:8),for(var i=0;i<stops.length;i++) _RouteStop(index:i,place:stops[i],previous:i==0?null:stops[i-1],next:i==stops.length-1?null:stops[i+1]),
      Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Food stops near this tour',style:TextStyle(fontWeight:FontWeight.bold)),
        for(final f in widget.places.where((p)=>milesBetween(start,p)<=2&&(p.category.toLowerCase().contains('food')||['Chelsea Market','Chinatown','Little Italy','Stone Street','Union Square'].contains(p.name))))
          ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:const Icon(Icons.restaurant,color:Color(0xffc35a21)),title:Text(f.name),subtitle:Text('${milesBetween(start,f).toStringAsFixed(1)} mi from the start'),trailing:const Icon(Icons.directions_walk),onTap:()=>_openWalk(start,f)),
      ]))),
      FilledButton.icon(onPressed:stops.length>1?()=>_openWalk(stops.first,stops[1]):null,icon:const Icon(Icons.navigation),label:const Text('Open first walking leg in Google Maps')),
      const Padding(padding:EdgeInsets.only(top:8),child:Text('Offline stop ordering and walking times are estimates. Google Maps calculates the actual pedestrian street route when opened.',style:TextStyle(fontSize:11,color:Colors.black54))),
    ]));
  }
}
class _Metric extends StatelessWidget{final String value,label;const _Metric({required this.value,required this.label});@override Widget build(BuildContext context)=>Column(children:[Text(value,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:19)),Text(label,style:const TextStyle(color:Color(0xffc4d7f6),fontSize:9))]);}
class _RouteStop extends StatelessWidget{
  final int index;final Place place;final Place? previous,next;const _RouteStop({required this.index,required this.place,required this.previous,required this.next});
  @override Widget build(BuildContext context){final mi=previous==null?0:_legMiles(previous!,place);final mins=previous==null?0:_legMinutes(previous!,place);return Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
    SizedBox(width:38,child:Column(children:[CircleAvatar(radius:15,backgroundColor:index==0?const Color(0xff16834a):_blue,child:Text(index==0?'S':'$index',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold))),if(next!=null)Container(width:3,height:75,color:_blue)])),
    Expanded(child:Card(child:ListTile(title:Text(place.name,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text(index==0?'START POINT · ${place.borough}':'${place.category} · ${mi.toStringAsFixed(1)} mi · $mins min walk'),trailing:index==0?null:IconButton(onPressed:()=>_openWalk(previous!,place),icon:const Icon(Icons.directions_walk))))),
  ]);}
}

class OfflineAssistantPage extends StatefulWidget{final List<Place> places;const OfflineAssistantPage({super.key,required this.places});@override State<OfflineAssistantPage> createState()=>_OfflineAssistantPageState();}
class _OfflineAssistantPageState extends State<OfflineAssistantPage>{
  final input=TextEditingController();final scroll=ScrollController();final speech=stt.SpeechToText();final tts=FlutterTts();
  final List<_ChatLine> messages=[const _ChatLine(false,'Hello! I am your Karthik NYC offline travel assistant. Ask me for nearby attractions, walking routes, food stops or a place summary.')];
  bool listening=false,speaking=false,speechReady=false;
  @override void initState(){super.initState();_initVoice();}
  Future<void> _initVoice()async{try{speechReady=await speech.initialize(onStatus:(s){if(mounted)setState(()=>listening=s=='listening');},onError:(_){if(mounted)setState(()=>listening=false);});await tts.setLanguage('en-US');await tts.setSpeechRate(0.48);}catch(_){}if(mounted)setState((){});}
  Place? _find(String q){final s=q.toLowerCase();for(final p in widget.places){if(s.contains(p.name.toLowerCase()))return p;}return null;}
  List<Place> _near(Place start){final pool=widget.places.where((p)=>p.id!=start.id&&milesBetween(start,p)<=2).toList();final out=<Place>[];var cur=start;while(pool.isNotEmpty){pool.sort((a,b)=>milesBetween(cur,a).compareTo(milesBetween(cur,b)));cur=pool.removeAt(0);out.add(cur);}return out;}
  String _answer(String q){
    final s=q.toLowerCase();final start=_find(q);
    if(s=='hi'||s=='hello'||s.contains('help')||s.contains('what can you'))return 'I work offline using the attractions bundled in this app. Try “I am at Grand Central Terminal, what is nearby?”, “Find food near Times Square”, “Plan a walking route from Port Authority Bus Terminal”, or ask about Central Park.';
    if(start!=null&&(s.contains('near')||s.contains('around')||s.contains('route')||s.contains('walk')||s.contains('food')||s.contains('at ')||s.contains('from '))){
      final list=_near(start);final food=list.where((p)=>p.category.toLowerCase().contains('food')||['Chelsea Market','Chinatown','Little Italy','Stone Street','Union Square'].contains(p.name)).toList();final use=s.contains('food')?food:list;
      if(use.isEmpty)return 'I could not find matching places within 2 miles of ${start.name} in the offline catalogue.';
      final top=use.take(8).toList();final lines=<String>[];for(var i=0;i<top.length;i++){final prev=i==0?start:top[i-1];lines.add('${i+1}. ${top[i].name} — about ${_legMiles(prev,top[i]).toStringAsFixed(1)} mi / ${_legMinutes(prev,top[i])} min from the previous stop.');}
      return 'Starting at ${start.name}, here are nearby ${s.contains('food')?'food and market stops':'attractions'} within 2 miles, ordered by nearest next stop:\n${lines.join('\n')}\n\nThese are offline estimates, not exact street directions. Open Nearby or Routes for the connected tour.';
    }
    if(start!=null)return '${start.name} is in ${start.borough}. ${start.description} Ask “what is nearby?” to find attractions within 2 miles.';
    if(s.contains('weather'))return 'A fresh weather forecast needs internet. Attraction search and this assistant work offline.';
    if(s.contains('direction')||s.contains('google maps'))return 'I can suggest an offline stop order. Tap the walking icon beside a route leg to open real pedestrian directions in Google Maps.';
    return 'I could not match that to the offline NYC guide. Try Times Square, Grand Central Terminal, Port Authority, Central Park, 9/11 Memorial, Statue of Liberty, or ask for nearby attractions.';
  }
  Future<void> _send([String? value])async{final q=(value??input.text).trim();if(q.isEmpty)return;input.clear();setState((){messages.add(_ChatLine(true,q));messages.add(_ChatLine(false,_answer(q)));});await Future.delayed(const Duration(milliseconds:80));if(scroll.hasClients)scroll.animateTo(scroll.position.maxScrollExtent,duration:const Duration(milliseconds:250),curve:Curves.easeOut);}
  Future<void> _listen()async{if(!speechReady){await _initVoice();if(!speechReady&&mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Speech recognition unavailable. Check microphone permission and install an offline speech pack on Android.')));return;}}if(listening){await speech.stop();setState(()=>listening=false);return;}await speech.listen(onResult:(r){input.text=r.recognizedWords;if(r.finalResult)_send(r.recognizedWords);if(mounted)setState((){});},listenFor:const Duration(seconds:25),pauseFor:const Duration(seconds:3),partialResults:true,localeId:'en_US',onDevice:true);if(mounted)setState(()=>listening=true);}
  Future<void> _speak()async{if(speaking){await tts.stop();setState(()=>speaking=false);return;}final last=messages.lastWhere((m)=>!m.user);setState(()=>speaking=true);await tts.speak(last.text);if(mounted)setState(()=>speaking=false);}
  @override void dispose(){input.dispose();scroll.dispose();speech.stop();tts.stop();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Row(children:[Icon(Icons.smart_toy,color:Color(0xff9ed0ff)),SizedBox(width:9),Text('NYC AI Assistant')]),actions:[Container(margin:const EdgeInsets.only(right:12,top:15,bottom:15),padding:const EdgeInsets.symmetric(horizontal:9,vertical:3),decoration:BoxDecoration(color:const Color(0xff147a45),borderRadius:BorderRadius.circular(20)),child:const Center(child:Text('OFFLINE',style:TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.bold))))]),
    body:Column(children:[
      Expanded(child:ListView.builder(controller:scroll,padding:const EdgeInsets.all(12),itemCount:messages.length,itemBuilder:(context,i){final m=messages[i];return Align(alignment:m.user?Alignment.centerRight:Alignment.centerLeft,child:Container(constraints:BoxConstraints(maxWidth:MediaQuery.of(context).size.width*.86),margin:const EdgeInsets.symmetric(vertical:5),padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:m.user?_blue:Colors.white,borderRadius:BorderRadius.circular(16),boxShadow:const[BoxShadow(color:Color(0x10000000),blurRadius:4,offset:Offset(0,2))]),child:Text(m.text,style:TextStyle(color:m.user?Colors.white:_ink,height:1.35))));})),
      SizedBox(height:46,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:10),children:[ActionChip(label:const Text('Nearby from Grand Central'),onPressed:()=>_send('I am at Grand Central Terminal. What attractions are nearby?')),const SizedBox(width:6),ActionChip(label:const Text('Food near Times Square'),onPressed:()=>_send('Find food near Times Square')),const SizedBox(width:6),ActionChip(label:const Text('Port Authority route'),onPressed:()=>_send('Plan a walking route from Port Authority Bus Terminal'))])),
      SafeArea(top:false,child:Padding(padding:const EdgeInsets.fromLTRB(10,8,10,10),child:Row(children:[
        IconButton.filledTonal(onPressed:_listen,tooltip:'Speak your question',icon:Icon(listening?Icons.stop:Icons.mic,color:listening?Colors.red:_blue)),const SizedBox(width:5),
        Expanded(child:TextField(controller:input,textInputAction:TextInputAction.send,onSubmitted:(_)=>_send(),decoration:const InputDecoration(hintText:'Ask anything about NYC…',border:OutlineInputBorder(borderRadius:BorderRadius.all(Radius.circular(25))),contentPadding:EdgeInsets.symmetric(horizontal:15,vertical:12)))),
        IconButton.filled(onPressed:()=>_send(),icon:const Icon(Icons.send)),IconButton(onPressed:_speak,tooltip:speaking?'Stop speaking':'Read last answer aloud',icon:Icon(speaking?Icons.volume_off:Icons.volume_up,color:_blue)),
      ]))),
    ]),
  );
}
class _ChatLine{final bool user;final String text;const _ChatLine(this.user,this.text);}
