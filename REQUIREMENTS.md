# Karthik NYC Tour — Updated Product Requirements

## Product
A personal NYC sightseeing app for Android and iPhone, built with React Native, Expo and TypeScript. The experience is map-first and supports flexible self-guided walking exploration rather than a fixed day-by-day itinerary.

## Core requirements
1. Show at least 50 NYC attractions across Manhattan, Brooklyn, Queens, the Bronx and Staten Island.
2. Include Bronx Zoo, Central Park Zoo, Queens Zoo, Prospect Park Zoo, Staten Island Zoo and New York Aquarium.
3. Show attraction name, category, borough, description, map location and photo.
4. Provide attraction search and category filters.
5. Use the phone's current GPS location, with permission handling.
6. Let the user select any attraction or current location as a starting point.
7. Provide walking-only directions. Do not offer public-transit routing.
8. Support flexible exploration: discover nearby attractions, add/remove stops, show walking distance/time, save places/routes and mark places visited.
9. Discover nearby restaurants across cuisines, including Indian restaurants. Live restaurant results require internet.
10. Persist saved and visited places on-device.
11. Keep attraction records available offline. Cache attraction photos after online viewing/download.
12. Clearly disclose that live map tiles, restaurant results and fresh walking directions need internet. Full offline maps and offline turn-by-turn routing are not included unless implemented separately.

## Required screens / modules
- Explore map and attraction list
- Attraction details and photo gallery
- Search and category filters
- Saved places and visited places
- Nearby restaurants search
- Walking route hand-off to Google Maps
- Settings/about, permissions and offline-status explanation

## Technical requirements
- React Native + Expo + TypeScript
- Google Maps native map provider, with restricted API keys supplied through build configuration/secrets
- Expo Location for foreground GPS
- AsyncStorage for saved/visited data
- Expo Image disk caching for viewed attraction images
- Android APK build through EAS; iOS build through EAS/Xcode with Apple account requirements

## Acceptance criteria
- App launches on Android and iOS builds without TypeScript or missing-module errors.
- At least 50 attractions appear in the list and map.
- Search and category filters work.
- Location permission denial is handled gracefully.
- Walking directions explicitly use walking mode.
- Saved and visited state persists after app restart.
- Restaurant search can open general and Indian restaurant searches.
- Offline limitations are clearly described and not overstated.

## Current implementation gaps identified during repository review
- `src/places.ts` was missing although `App.tsx` imports it; this prevents a successful compile.
- `src/screens/HomeScreen.tsx` exists but is empty and is not currently used by the root `App.tsx`.
- Current app supports one-destination walking directions handed off to Google Maps; multi-stop route planning, in-app walking-time calculations and route saving still need implementation.
- Current restaurant actions open Google Maps search; they do not provide an in-app restaurant results catalogue.
- Attraction image field needs verified, attraction-specific photo URLs and a photo-gallery/download manager. The accompanying `places.ts` uses a temporary shared image placeholder, not final attraction photos.
- A real Google Maps API key must be configured securely for native map tiles.
