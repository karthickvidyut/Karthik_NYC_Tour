import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';

class AiPlace {
  final String id, name, borough, category, description;
  final double lat, lng;
  const AiPlace({required this.id, required this.name, required this.borough, required this.category, required this.description, required this.lat, required this.lng});
}

class _AiMessage { final String text; final bool user; const _AiMessage(this.text, this.user); }

class AiAssistantPage extends StatefulWidget {
  final List<AiPlace> places;
  final double? latitude, longitude;
  final String weather;
  const AiAssistantPage({super.key, required this.places, required this.latitude, required this.longitude, required this.weather});
  @override State<AiAssistantPage> createState() => _AiAssistantPageState();
}

class _AiAssistantPageState extends State<AiAssistantPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _speech = SpeechToText();
  final _tts = FlutterTts();
  final List<_AiMessage> _messages = [const _AiMessage('Hello! I am your offline NYC Tour Assistant. Ask about attractions, nearby places or a sightseeing plan. You can type or use the microphone.', false)];
  bool _speechReady = false, _listening = false, _speaking = false;
  String _voiceStatus = 'Offline guide · no AI API · no subscription';

  @override void initState() { super.initState(); _setupVoice(); }
  Future<void> _setupVoice() async {
    try {
      await _tts.setLanguage('en-US'); await _tts.setSpeechRate(0.48); await _tts.setPitch(1.0);
      _tts.setCompletionHandler(() { if (mounted) setState(() => _speaking = false); });
      _tts.setErrorHandler((_) { if (mounted) setState(() => _speaking = false); });
    } catch (_) {}
    try {
      _speechReady = await _speech.initialize(
        onStatus: (s) { if (mounted) setState(() => _listening = s == 'listening'); },
        onError: (_) { if (mounted) setState(() { _listening = false; _voiceStatus = 'Speech recognition unavailable. Text chat still works.'; }); },
        debugLogging: false,
      );
      if (mounted) setState(() {});
    } catch (_) { if (mounted) setState(() => _voiceStatus = 'Phone speech service unavailable. Text chat is ready.'); }
  }
  @override void dispose() { _input.dispose(); _scroll.dispose(); _speech.stop(); _tts.stop(); super.dispose(); }

  double _miles(AiPlace p) {
    if (widget.latitude == null || widget.longitude == null) return double.infinity;
    const r = 3958.8;
    final a1 = widget.latitude! * math.pi / 180, a2 = p.lat * math.pi / 180;
    final dLat = (p.lat - widget.latitude!) * math.pi / 180, dLon = (p.lng - widget.longitude!) * math.pi / 180;
    final a = math.pow(math.sin(dLat / 2), 2) + math.cos(a1) * math.cos(a2) * math.pow(math.sin(dLon / 2), 2);
    return 2 * r * math.asin(math.sqrt(a));
  }
  List<AiPlace> _nearest() { final a = List<AiPlace>.from(widget.places); a.sort((x,y) => _miles(x).compareTo(_miles(y))); return a; }

  String _answer(String raw) {
    final q = raw.toLowerCase().trim();
    if (q.isEmpty) return 'Please ask a question about New York City.';
    if (q.contains('weather')) return 'Weather information stored in the app: ${widget.weather}. Refreshing live weather needs internet; this assistant itself works offline.';
    if (q.contains('food') || q.contains('restaurant') || q.contains('eat') || q.contains('bakery')) return 'Live restaurant listings, menus and opening hours are not stored offline. When online, tap Online food search below to open Google Maps.';
    if (q.contains('nearby') || q.contains('nearest') || q.contains('near me') || q.contains('closest')) {
      if (widget.latitude == null || widget.longitude == null) return 'I do not have your GPS location. Enable location permission on the main screen, then reopen me.';
      return 'Five attractions closest to your GPS location by straight-line distance (not walking distance):\n' + _nearest().take(5).map((p) => '• ${p.name} — ${_miles(p).toStringAsFixed(1)} miles; ${p.borough}. ${p.description}').join('\n');
    }
    if (q.contains('plan') || q.contains('tour') || q.contains('itinerary')) {
      var list = _nearest().where((p) => _miles(p).isFinite).take(5).toList();
      if (list.isEmpty) { for (final n in ['Times Square','Bryant Park','New York Public Library','Grand Central Terminal',"St. Patrick's Cathedral"]) { for (final p in widget.places) { if (p.name == n) { list.add(p); break; } } } }
      if (list.isEmpty) return 'I could not find enough saved attractions to prepare a tour.';
      return 'Here is a five-stop starter sightseeing plan:\n' + list.asMap().entries.map((e) => '${e.key + 1}. ${e.value.name} — ${e.value.description}').join('\n') + '\n\nThis is a suggested order, not a verified walking route. Use Google Maps for live walking directions.';
    }
    if (q == 'hi' || q == 'hello' || q.contains('help') || q.contains('what can you do')) return 'I can search the 101 attractions stored in this app, explain places, find the closest attractions using GPS and suggest a simple tour. Try “Tell me about Central Park”, “Find museums” or “Plan a NYC tour”.';
    final words = q.split(RegExp(r'[^a-z0-9]+')).where((w) => w.length > 2 && !['the','and','for','tell','about','what','where','show','find','give','please'].contains(w)).toList();
    final ranked = <MapEntry<AiPlace,int>>[];
    for (final p in widget.places) {
      final all = '${p.name} ${p.borough} ${p.category} ${p.description}'.toLowerCase(); var score = 0;
      for (final w in words) { if (p.name.toLowerCase().contains(w)) score += 5; else if (p.category.toLowerCase().contains(w)) score += 3; else if (all.contains(w)) score++; }
      if (score > 0) ranked.add(MapEntry(p, score));
    }
    ranked.sort((a,b) => b.value.compareTo(a.value));
    if (ranked.isNotEmpty) return ranked.take(4).map((e) => '${e.key.name} (${e.key.borough} · ${e.key.category})\n${e.key.description}').join('\n\n');
    return 'I could not match that to the offline guide. Try an attraction name, borough or category such as museum, park or landmark. My local knowledge is based on the attractions bundled with this app.';
  }

  Future<void> _send([String? voiceText]) async {
    final q = (voiceText ?? _input.text).trim(); if (q.isEmpty) return;
    _input.clear(); if (_listening) await _speech.stop();
    final a = _answer(q); setState(() { _messages.add(_AiMessage(q,true)); _messages.add(_AiMessage(a,false)); });
    WidgetsBinding.instance.addPostFrameCallback((_) { if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds:250), curve: Curves.easeOut); });
    await _speak(a);
  }
  Future<void> _listen() async {
    if (_listening) { await _speech.stop(); return; }
    if (!_speechReady) await _setupVoice();
    if (!_speechReady) { setState(() => _voiceStatus = 'Enable microphone permission and check the phone speech service. Text chat still works.'); return; }
    setState(() => _voiceStatus = 'Listening · on-device recognition requested when supported by your phone');
    try {
      await _speech.listen(onResult: (r) { if (!mounted) return; _input.text = r.recognizedWords; _input.selection = TextSelection.collapsed(offset:_input.text.length); setState(() {}); if (r.finalResult && r.recognizedWords.trim().isNotEmpty) _send(r.recognizedWords); },
        listenOptions: SpeechListenOptions(onDevice:true, partialResults:true, cancelOnError:true, listenMode:ListenMode.dictation));
    } catch (_) { if (mounted) setState(() => _voiceStatus = 'Offline speech recognition is not supported by this phone service. Type your question instead.'); }
  }
  Future<void> _speak(String s) async { try { await _tts.stop(); if (mounted) setState(() => _speaking = true); await _tts.speak(s); } catch (_) { if (mounted) setState(() => _speaking = false); } }
  Future<void> _foodSearch() async { final o = widget.latitude == null ? 'New York City' : '${widget.latitude},${widget.longitude}'; final u = Uri.parse('https://www.google.com/maps/search/?api=1&query=' + Uri.encodeComponent('restaurants and bakeries near ' + o)); await launchUrl(u, mode:LaunchMode.externalApplication); }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Column(crossAxisAlignment:CrossAxisAlignment.start, children:[Text('NYC Tour Assistant'),Text('Offline personal guide',style:TextStyle(fontSize:11,fontWeight:FontWeight.normal))]), actions:[IconButton(tooltip:_speaking?'Stop speaking':'Read last answer',onPressed:() async { if (_speaking) { await _tts.stop(); setState(()=>_speaking=false); } else { await _speak(_messages.lastWhere((m)=>!m.user).text); } },icon:Icon(_speaking?Icons.volume_off:Icons.volume_up))]),
    body: Column(children:[
      Container(width:double.infinity,margin:const EdgeInsets.fromLTRB(12,8,12,4),padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:Theme.of(context).colorScheme.secondaryContainer,borderRadius:BorderRadius.circular(12)),child:Row(children:[const Icon(Icons.offline_bolt),const SizedBox(width:8),Expanded(child:Text(_voiceStatus,style:const TextStyle(fontSize:12)))])),
      SizedBox(height:44,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:8),children:['Plan a NYC tour','Nearest attractions','Tell me about Central Park','Find museums'].map((s)=>Padding(padding:const EdgeInsets.symmetric(horizontal:4),child:ActionChip(label:Text(s),onPressed:()=>_send(s)))).toList())),
      Expanded(child:ListView.builder(controller:_scroll,padding:const EdgeInsets.all(12),itemCount:_messages.length,itemBuilder:(context,i){final m=_messages[i];return Align(alignment:m.user?Alignment.centerRight:Alignment.centerLeft,child:Container(constraints:BoxConstraints(maxWidth:MediaQuery.of(context).size.width*.84),margin:const EdgeInsets.symmetric(vertical:5),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:m.user?Theme.of(context).colorScheme.primaryContainer:Theme.of(context).colorScheme.surfaceContainerHighest,borderRadius:BorderRadius.circular(16)),child:Text(m.text)));})),
      SafeArea(top:false,child:Padding(padding:const EdgeInsets.fromLTRB(10,6,10,8),child:Row(children:[IconButton.filledTonal(tooltip:_listening?'Stop listening':'Ask by voice',onPressed:_listen,icon:Icon(_listening?Icons.stop:Icons.mic)),const SizedBox(width:6),Expanded(child:TextField(controller:_input,textInputAction:TextInputAction.send,onSubmitted:(_)=>_send(),decoration:const InputDecoration(hintText:'Ask about NYC…',border:OutlineInputBorder(),isDense:true))),const SizedBox(width:6),IconButton.filled(onPressed:()=>_send(),icon:const Icon(Icons.send))]))),
      Padding(padding:const EdgeInsets.only(bottom:4),child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[TextButton.icon(onPressed:_foodSearch,icon:const Icon(Icons.restaurant,size:16),label:const Text('Online food search',style:TextStyle(fontSize:11))),TextButton.icon(onPressed:()=>_speak('Welcome to Karthik NYC Tour. Ask me about attractions and tour ideas.'),icon:const Icon(Icons.volume_up,size:16),label:const Text('Test voice',style:TextStyle(fontSize:11)))])),
    ]),
  );
}
