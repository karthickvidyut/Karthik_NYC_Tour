# Karthik NYC Tour — Combined walking directions + map symbols update

This package contains complete replacement files for the Flutter app:
- `lib/main.dart`
- `lib/tour_screens.dart`
- `pubspec.yaml`

Keep your existing project assets, especially `assets/places.json` and `assets/images/nyc_app_icon.png`.

## 1. Walking directions screen
- Displays the online pedestrian route on the in-app map.
- Adds an in-app turn-by-turn step list from the Valhalla pedestrian route response.
- Uses the street name returned by the routing service when available.
- If a step says `unnamed road`, the app replaces that phrase with a clearer turn/continue instruction. If no street name is supplied, it uses a neutral phrase such as `Continue along the route`; it does not invent a street name.
- The `Open walking directions online` button still opens OpenStreetMap in the browser. OpenStreetMap's own page is external to the app, so its wording and `unnamed road` labels cannot be controlled by this app.

## 2. Itinerary map labels and symbols
- Map pins show a small category symbol and a shortened place label instead of a number-only pin.
- Food symbols: pizza, taco, chai/tea, and general food.
- Other symbols: popular street, museum/gallery, park/garden, viewpoint, religious site, transit, shopping, and general attraction.
- Pin colours follow the category; the selected starting place is green and the destination is orange on a walking-leg map.
- Adds a map legend for Pizza, Taco, Chai, Food, Street, and Attraction.

## 3. Existing discovery behaviour retained
- Keeps the 2-mile discovery radius.
- Shows all matching stops; there is no six-stop cap.
- Keeps popular streets as discoverable destinations.

## Install
1. Back up your current `lib/main.dart`, `lib/tour_screens.dart`, and `pubspec.yaml`.
2. Replace those three files with the versions in this ZIP.
3. Keep the existing `assets` folder.
4. From the Flutter project folder run:

```bash
flutter clean
flutter pub get
flutter analyze
flutter build apk --release
```

## Service and verification notes
- Online map tiles use OpenStreetMap.
- Online pedestrian routes use the public Valhalla demo endpoint. Public community endpoints have fair-use limits and no uptime guarantee.
- This package has not been compiled or run through `flutter analyze` here because the Flutter/Dart SDK is not installed in this environment.
- `userAgentPackageName` is currently `com.example.karthik_nyc_tour`. If your Android application ID is different, update that value to match your existing application ID; do not change the Android application ID or signing configuration as part of this update.
