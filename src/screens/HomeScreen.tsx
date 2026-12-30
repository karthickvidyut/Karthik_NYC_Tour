import React, { useEffect, useMemo, useState } from 'react';
import {
  Alert, FlatList, Linking, Platform, SafeAreaView, StyleSheet,
  Text, TextInput, TouchableOpacity, View
} from 'react-native';
import MapView, { Marker, PROVIDER_GOOGLE, Region } from 'react-native-maps';
import * as Location from 'expo-location';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { Image } from 'expo-image';
import { StatusBar } from 'expo-status-bar';
import { places, Place } from '../places';
import { extraPlaces } from '../extraPlaces';
const allPlaces: Place[] = [...places, ...extraPlaces];

const CATEGORIES = ['All','Landmark','Park','Museum','Zoo','Aquarium','Garden','Observation Deck','Neighborhood','Food & Market','Waterfront','Recreation','Rooftop Garden','Rooftop & Viewpoint','Pocket Park','Memorial','Historic Site','Historic Street','Historic Marker','Public Plaza','Photo Spot','Park Feature','Public Art','Small Attraction','Viewpoint'];
const INITIAL_REGION: Region = { latitude: 40.7549, longitude: -73.9840, latitudeDelta: 0.095, longitudeDelta: 0.095 };
const SAVED_KEY = 'karthik_nyc_saved';
const VISITED_KEY = 'karthik_nyc_visited';

const distanceKm = (a: {latitude:number;longitude:number}, b: {latitude:number;longitude:number}) => {
  const rad = (n:number) => n * Math.PI / 180;
  const dLat = rad(b.latitude-a.latitude);
  const dLon = rad(b.longitude-a.longitude);
  const h = Math.sin(dLat/2)**2 + Math.cos(rad(a.latitude))*Math.cos(rad(b.latitude))*Math.sin(dLon/2)**2;
  return 6371 * 2 * Math.atan2(Math.sqrt(h), Math.sqrt(1-h));
};
const coord = (p: Place) => ({ latitude: p.lat, longitude: p.lng });

export function HomeScreen() {
  const [query, setQuery] = useState('');
  const [category, setCategory] = useState('All');
  const [saved, setSaved] = useState<string[]>([]);
  const [visited, setVisited] = useState<string[]>([]);
  const [selected, setSelected] = useState<Place | null>(null);
  const [region, setRegion] = useState(INITIAL_REGION);
  const [userLoc, setUserLoc] = useState<{latitude:number;longitude:number} | null>(null);
  const [tab, setTab] = useState<'Explore'|'Saved'>('Explore');
  const [routeStops, setRouteStops] = useState<string[]>([]);

  useEffect(() => {
    (async () => {
      try {
        const [s, v] = await Promise.all([AsyncStorage.getItem(SAVED_KEY), AsyncStorage.getItem(VISITED_KEY)]);
        if (s) setSaved(JSON.parse(s));
        if (v) setVisited(JSON.parse(v));
      } catch {
        Alert.alert('Storage issue', 'Saved and visited places could not be loaded.');
      }
    })();
  }, []);

  const persistIds = async (key: string, ids: string[], setter: (x:string[])=>void) => {
    setter(ids);
    try { await AsyncStorage.setItem(key, JSON.stringify(ids)); }
    catch { Alert.alert('Storage issue', 'Your change could not be saved on this device.'); }
  };

  const locate = async () => {
    try {
      const permission = await Location.requestForegroundPermissionsAsync();
      if (permission.status !== 'granted') {
        Alert.alert('Location permission', 'Allow location access to centre the map on you.');
        return;
      }
      const pos = await Location.getCurrentPositionAsync({ accuracy: Location.Accuracy.Balanced });
      const loc = { latitude: pos.coords.latitude, longitude: pos.coords.longitude };
      setUserLoc(loc);
      setRegion({ ...loc, latitudeDelta: 0.035, longitudeDelta: 0.035 });
    } catch {
      Alert.alert('Location unavailable', 'Please check GPS/location settings and try again.');
    }
  };

  const visible = useMemo(() => allPlaces.filter(p =>
    (category === 'All' || p.category === category) &&
    (`${p.name} ${p.borough} ${p.category}`).toLowerCase().includes(query.toLowerCase()) &&
    (tab !== 'Saved' || saved.includes(p.id))
  ), [query, category, tab, saved]);

  const toggleSave = (p:Place) => persistIds(SAVED_KEY, saved.includes(p.id) ? saved.filter(x=>x!==p.id) : [...saved,p.id], setSaved);
  const toggleVisited = (p:Place) => persistIds(VISITED_KEY, visited.includes(p.id) ? visited.filter(x=>x!==p.id) : [...visited,p.id], setVisited);
  const toggleStop = (p:Place) => setRouteStops(old => old.includes(p.id) ? old.filter(x=>x!==p.id) : [...old,p.id]);

  const routePlaces = routeStops.map(id => allPlaces.find(p=>p.id===id)).filter((p):p is Place => !!p);
  const routeDistance = useMemo(() => {
    if (routePlaces.length < 2) return 0;
    let total = 0;
    for (let i=1;i<routePlaces.length;i++) total += distanceKm(coord(routePlaces[i-1]), coord(routePlaces[i]));
    if (userLoc) total += distanceKm(userLoc, coord(routePlaces[0]));
    return total;
  }, [routeStops, userLoc]);

  const openWalkingRoute = async () => {
    if (!routePlaces.length) {
      Alert.alert('Add route stops', 'Choose one or more attractions using “Add stop”.');
      return;
    }
    const origin = userLoc ? `${userLoc.latitude},${userLoc.longitude}` : `${routePlaces[0].lat},${routePlaces[0].lng}`;
    const destinationPlace = routePlaces.length > 1 ? routePlaces[routePlaces.length-1] : routePlaces[0];
    const intermediate = routePlaces.slice(userLoc ? 0 : 1, -1);
    const params = [
      `api=1`,
      `origin=${encodeURIComponent(origin)}`,
      `destination=${encodeURIComponent(`${destinationPlace.lat},${destinationPlace.lng}`)}`,
      `travelmode=walking`,
      ...(intermediate.length ? [`waypoints=${encodeURIComponent(intermediate.map(p=>`${p.lat},${p.lng}`).join('|'))}`] : [])
    ].join('&');
    const url = `https://www.google.com/maps/dir/?${params}`;
    try { await Linking.openURL(url); }
    catch { Alert.alert('Cannot open Maps', 'Install or enable Google Maps and try again.'); }
  };

  const openRestaurants = async (indian:boolean) => {
    const loc = userLoc ? `${userLoc.latitude},${userLoc.longitude}` : 'New York City';
    const term = indian ? 'Indian restaurants' : 'restaurants';
    const url = `https://www.google.com/maps/search/${encodeURIComponent(`${term} near ${loc}`)}`;
    try { await Linking.openURL(url); } catch { Alert.alert('Cannot open Maps', 'Please try again.'); }
  };

  const renderPlace = ({item}:{item:Place}) => (
    <TouchableOpacity style={styles.placeRow} onPress={() => {
      setSelected(item);
      setRegion({latitude:item.lat,longitude:item.lng,latitudeDelta:0.025,longitudeDelta:0.025});
    }}>
      <Image source={{uri:item.image}} style={styles.thumb} contentFit="cover" cachePolicy="disk"/>
      <View style={{flex:1}}>
        <Text style={styles.placeName}>{item.name}</Text>
        <Text style={styles.muted}>{item.category} · {item.borough}</Text>
        <Text style={styles.desc} numberOfLines={2}>{item.description}</Text>
      </View>
      <TouchableOpacity onPress={()=>toggleSave(item)} style={styles.save}>
        <Text style={{fontSize:20}}>{saved.includes(item.id)?'★':'☆'}</Text>
      </TouchableOpacity>
    </TouchableOpacity>
  );

  return (
    <SafeAreaView style={styles.safe}>
      <StatusBar style="dark"/>
      <View style={styles.header}>
        <View><Text style={styles.brand}>KARTHIK NYC TOUR</Text><Text style={styles.sub}>Discover New York on foot</Text></View>
        <TouchableOpacity style={styles.locate} onPress={locate}><Text style={styles.locateText}>◎ My location</Text></TouchableOpacity>
      </View>
      <View style={styles.searchWrap}>
        <TextInput value={query} onChangeText={setQuery} placeholder="Search attractions, boroughs…" placeholderTextColor="#7b8492" style={styles.search}/>
      </View>
      <View style={styles.actions}>
        <TouchableOpacity style={styles.action} onPress={()=>openRestaurants(false)}><Text style={styles.actionText}>🍽 Nearby food</Text></TouchableOpacity>
        <TouchableOpacity style={styles.action} onPress={()=>openRestaurants(true)}><Text style={styles.actionText}>🥘 Indian food</Text></TouchableOpacity>
        <TouchableOpacity style={styles.action} onPress={()=>setTab(tab==='Explore'?'Saved':'Explore')}><Text style={styles.actionText}>{tab==='Explore'?'★ Saved':'⌖ Explore'}</Text></TouchableOpacity>
      </View>
      <FlatList horizontal data={CATEGORIES} keyExtractor={x=>x} showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chips}
        renderItem={({item})=><TouchableOpacity onPress={()=>setCategory(item)} style={[styles.chip,category===item&&styles.chipActive]}>
          <Text style={[styles.chipText,category===item&&styles.chipTextActive]}>{item}</Text>
        </TouchableOpacity>}/>
      <View style={styles.mapWrap}>
        <MapView style={StyleSheet.absoluteFill} provider={Platform.OS==='android'?PROVIDER_GOOGLE:undefined}
          initialRegion={INITIAL_REGION} region={region} onRegionChangeComplete={setRegion}
          showsUserLocation={!!userLoc} showsMyLocationButton={false}>
          {visible.map(p=><Marker key={p.id} coordinate={coord(p)} title={p.name} description={p.category} onPress={()=>setSelected(p)}/>)}
        </MapView>
        <View style={styles.mapCount}><Text style={styles.mapCountText}>{visible.length} places · Walking only</Text></View>
      </View>

      <View style={styles.routePanel}>
        <View style={{flex:1}}>
          <Text style={styles.routeTitle}>Walking route · {routePlaces.length} stops</Text>
          <Text style={styles.muted}>{routePlaces.length>1 ? `Approx. ${routeDistance.toFixed(1)} km between stops · ${Math.ceil(routeDistance/4.5*60)} min walking estimate` : 'Open a place and add it to your route'}</Text>
        </View>
        <TouchableOpacity style={styles.routeButton} onPress={openWalkingRoute}><Text style={styles.routeButtonText}>Open route ↗</Text></TouchableOpacity>
      </View>

      <View style={styles.listHead}><Text style={styles.section}>{tab==='Saved'?'Saved places':'Explore attractions'}</Text><Text style={styles.muted}>{allPlaces.length} places</Text></View>
      <FlatList data={visible} keyExtractor={x=>x.id} renderItem={renderPlace} style={styles.list}
        ListEmptyComponent={<Text style={styles.empty}>No places match this search.</Text>}/>
      {selected&&<View style={styles.detail}>
        <TouchableOpacity style={styles.close} onPress={()=>setSelected(null)}><Text style={styles.closeText}>×</Text></TouchableOpacity>
        <Image source={{uri:selected.image}} style={styles.hero} contentFit="cover" cachePolicy="disk"/>
        <View style={styles.detailBody}>
          <Text style={styles.detailTitle}>{selected.name}</Text>
          <Text style={styles.muted}>{selected.category} · {selected.borough}</Text>
          <Text style={styles.desc}>{selected.description}</Text>
          <View style={styles.detailActions}>
            <TouchableOpacity style={styles.primary} onPress={()=>toggleStop(selected)}><Text style={styles.primaryText}>{routeStops.includes(selected.id)?'Remove stop −':'Add stop +'}</Text></TouchableOpacity>
            <TouchableOpacity style={styles.secondary} onPress={()=>toggleSave(selected)}><Text style={styles.secondaryText}>{saved.includes(selected.id)?'Saved ★':'Save ☆'}</Text></TouchableOpacity>
            <TouchableOpacity style={styles.secondary} onPress={()=>toggleVisited(selected)}><Text style={styles.secondaryText}>{visited.includes(selected.id)?'Visited ✓':'Mark visited'}</Text></TouchableOpacity>
          </View>
        </View>
      </View>}
      <View style={styles.footer}><Text style={styles.footerText}>Offline: attraction details and saved lists are stored on-device. Live map tiles, restaurant results and fresh walking directions need internet. Walking estimates are straight-line approximations, not Google route distances.</Text></View>
    </SafeAreaView>
  );
}

const styles=StyleSheet.create({
  safe:{flex:1,backgroundColor:'#f7f8fa'},header:{paddingHorizontal:16,paddingTop:8,paddingBottom:10,flexDirection:'row',alignItems:'center',justifyContent:'space-between'},
  brand:{fontSize:19,fontWeight:'900',letterSpacing:1.3,color:'#10233f'},sub:{fontSize:12,color:'#697586',marginTop:2},
  locate:{backgroundColor:'#e8f0ff',paddingHorizontal:12,paddingVertical:9,borderRadius:20},locateText:{fontWeight:'700',color:'#2457a6',fontSize:12},
  searchWrap:{paddingHorizontal:14},search:{backgroundColor:'#fff',borderWidth:1,borderColor:'#e2e6ec',borderRadius:12,paddingHorizontal:14,paddingVertical:11,fontSize:14,color:'#17243a'},
  actions:{flexDirection:'row',gap:7,paddingHorizontal:14,paddingTop:9},action:{backgroundColor:'#fff',borderWidth:1,borderColor:'#e3e7ee',borderRadius:9,paddingHorizontal:10,paddingVertical:8},actionText:{fontSize:11,fontWeight:'700',color:'#34445b'},
  chips:{paddingHorizontal:12,paddingVertical:9,gap:7},chip:{borderRadius:20,paddingHorizontal:12,paddingVertical:7,backgroundColor:'#e9edf3'},chipActive:{backgroundColor:'#173d70'},chipText:{fontSize:11,color:'#4b596d',fontWeight:'600'},chipTextActive:{color:'#fff'},
  mapWrap:{height:190,marginHorizontal:12,borderRadius:15,overflow:'hidden',backgroundColor:'#dfe7ef'},mapCount:{position:'absolute',top:10,left:10,backgroundColor:'#fff',borderRadius:8,paddingHorizontal:10,paddingVertical:6},mapCountText:{fontSize:11,fontWeight:'700',color:'#20334e'},
  routePanel:{marginHorizontal:12,marginTop:8,padding:9,borderRadius:11,backgroundColor:'#eaf0f8',flexDirection:'row',alignItems:'center',gap:8},routeTitle:{fontSize:12,fontWeight:'800',color:'#17243a'},routeButton:{backgroundColor:'#173d70',paddingHorizontal:11,paddingVertical:8,borderRadius:8},routeButtonText:{fontSize:11,fontWeight:'800',color:'#fff'},
  listHead:{paddingHorizontal:15,paddingTop:10,paddingBottom:5,flexDirection:'row',justifyContent:'space-between',alignItems:'center'},section:{fontSize:15,fontWeight:'800',color:'#17243a'},muted:{fontSize:11,color:'#7b8492'},
  list:{flex:1,paddingHorizontal:12},placeRow:{backgroundColor:'#fff',borderRadius:12,marginVertical:4,padding:8,flexDirection:'row',alignItems:'center',gap:10,borderWidth:1,borderColor:'#edf0f4'},
  thumb:{width:65,height:60,borderRadius:8,backgroundColor:'#e4e8ed'},placeName:{fontSize:13,fontWeight:'800',color:'#17243a'},desc:{fontSize:11,color:'#667386',marginTop:3,lineHeight:15},save:{paddingHorizontal:6},
  empty:{textAlign:'center',padding:25,color:'#6b7482'},detail:{position:'absolute',left:12,right:12,bottom:55,backgroundColor:'#fff',borderRadius:16,overflow:'hidden',elevation:8,shadowColor:'#000',shadowOpacity:.18,shadowRadius:12},
  close:{position:'absolute',right:8,top:7,zIndex:2,backgroundColor:'#fff',width:30,height:30,borderRadius:15,alignItems:'center',justifyContent:'center'},closeText:{fontSize:24,color:'#14243b',lineHeight:27},
  hero:{width:'100%',height:120,backgroundColor:'#e4e8ed'},detailBody:{padding:12},detailTitle:{fontSize:17,fontWeight:'900',color:'#14243b'},
  detailActions:{flexDirection:'row',gap:6,marginTop:10,flexWrap:'wrap'},primary:{backgroundColor:'#173d70',paddingHorizontal:12,paddingVertical:9,borderRadius:8},primaryText:{color:'#fff',fontWeight:'800',fontSize:11},
  secondary:{backgroundColor:'#eef2f7',paddingHorizontal:10,paddingVertical:9,borderRadius:8},secondaryText:{color:'#29405d',fontWeight:'700',fontSize:11},
  footer:{paddingHorizontal:13,paddingVertical:7,borderTopWidth:1,borderColor:'#e6e9ef',backgroundColor:'#fff'},footerText:{fontSize:9,color:'#778294',textAlign:'center'}
});
