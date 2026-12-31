# Karthik NYC Tour — Admission + Walking Map Route Update

This package contains complete replacement files for the Flutter app:
- `lib/main.dart`
- `lib/tour_screens.dart`
- `pubspec.yaml`

Keep your existing project assets, especially `assets/places.json` and `assets/images/nyc_app_icon.png`.

## 1. Admission labels
- Attraction cards and itinerary stop rows now show `FREE ACCESS`, `TICKET REQUIRED`, `FREE / CHECK`, or `CHECK ADMISSION`.
- Tap/long-press the small admission label to read the admission note.
- Outdoor public spaces are generally marked free; paid attractions such as observation decks, major museums, zoos, aquariums and selected gardens are marked ticket-required.
- Some places have mixed access. Examples: the 9/11 outdoor memorial is free but the museum is ticketed; Governors Island is free to enter but ferry fare can apply; the Coney Island boardwalk is free while rides are paid.
- The app does not hard-code ticket prices because prices, timed-entry rules, resident discounts, free days and special exhibitions change. Always verify the official venue site before visiting. `CHECK ADMISSION` means the entry policy is conditional or not safely classifiable as simply free/paid.

## 2. Walking route reliability and map interaction
- The primary route request uses Valhalla pedestrian routing.
- If Valhalla is unavailable or returns no usable route, the app automatically tries the OpenStreetMap routed-foot service as a second pedestrian-routing provider.
- On the Nearby map and Routes map, tap a stop pin to open the walking leg from the previous stop. The walking-leg page draws the returned road/path geometry and shows turn-by-turn steps, distance and estimated time.
- The route is still online-only. If both public routing services are unavailable, the app reports that no route could be loaded rather than drawing a fake straight-line road route.
- Public community routing and map-tile services have fair-use limits and no uptime guarantee.

## 3. Existing features retained
- 2-mile discovery radius and all matching stops (no six-stop cap).
- Popular streets remain discoverable.
- Pizza, taco, chai/tea, general food and place-category symbols remain in discovery and map pins.
- Existing saved/visited and offline catalogue features remain in place.

## Install
1. Back up your current `lib/main.dart`, `lib/tour_screens.dart`, and `pubspec.yaml`.
2. Replace those three files with the versions in this ZIP.
3. Keep your existing `assets` folder.
4. From the Flutter project folder run:

```bash
flutter clean
flutter pub get
flutter analyze
flutter build apk --release
```

## Verification notes
- This package has not been compiled or run through `flutter analyze` here because the Flutter/Dart SDK is not installed in this environment.
- The secondary route service could not be live-tested from this environment. Both routing providers require internet access on the phone.
- `userAgentPackageName` is currently `com.example.karthik_nyc_tour`. If your Android application ID is different, update that value to match your existing application ID; do not change the Android application ID or signing configuration as part of this update.
