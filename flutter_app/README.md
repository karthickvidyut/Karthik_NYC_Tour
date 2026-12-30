# Karthik NYC Tour — Flutter migration

This is a Flutter/Dart replacement for the existing Expo/React Native app.

## Included
- 101 bundled NYC attraction and hidden-gem records migrated from the repository catalogue.
- GPS location permission and current location.
- Search and category filtering, with no fixed result-count cap.
- Google Maps markers and external Google Maps walking directions.
- Food/bakery/street-food discovery via Google Maps search.
- Current weather and same-day high/low/rain chance via Open-Meteo.
- Saved and visited places persisted on-device.

## Important limitations
- Distances in the list are **straight-line estimates**, not pedestrian route distances. The Google Maps link opens a real walking route for the selected destination.
- Food search opens Google Maps; it does not yet provide an in-app ranked restaurant database.
- The bundled catalogue inherits approximate visitor-area coordinates and shared placeholder photo URLs from the existing TypeScript catalogue. Verify coordinates, access, hours, admission, and replace placeholder photos before public release.
- Weather needs internet. Map tiles and walking directions need internet. Saved/visited lists and bundled catalogue work offline.
- iOS builds require macOS and Xcode. Android APK builds can be produced using Flutter/Android tooling or a cloud build service.

## 1. Install Flutter on Mac
1. Install Flutter SDK using the official guide: https://docs.flutter.dev/get-started/install/macos
2. Install Android Studio and its Android SDK: https://developer.android.com/studio
3. Install Xcode from the Mac App Store for iPhone builds.
4. Open Terminal and run:
   ```bash
   flutter doctor
   ```

## 2. Create the project locally
Extract this ZIP, open Terminal in the extracted `Karthik_NYC_Tour_Flutter` folder, then run:
```bash
flutter create --platforms=android,ios .
flutter pub get
```
The generated platform folders are intentionally not included; Flutter creates them for your installed SDK versions.

## 3. Configure Google Maps
Create an API key in Google Cloud Console and enable **Maps SDK for Android** and **Maps SDK for iOS**. Restrict the key to your app identifiers and set billing/quotas.
- Android: add the key as `com.google.android.geo.API_KEY` metadata inside `<application>` in `android/app/src/main/AndroidManifest.xml`.
- iOS: configure the Google Maps SDK key in `ios/Runner/AppDelegate.swift` following the current Google Maps Flutter setup guide.
Do not commit an unrestricted production API key to a public repository.

Official setup: https://pub.dev/packages/google_maps_flutter

## 4. Run
```bash
flutter run
```

## 5. Build Android APK
```bash
flutter build apk --release
```
APK output:
`build/app/outputs/flutter-apk/app-release.apk`

## 6. Upload to GitHub using Android phone
1. Open https://github.com/karthickvidyut/Karthik_NYC_Tour
2. Download this ZIP and extract it on your phone.
3. In GitHub, create a new folder `flutter_app` (or upload the extracted contents at the repository root if you intend to replace the old app).
4. Upload `pubspec.yaml`, `README.md`, `lib/`, and `assets/` preserving their folders.
5. Commit to `main`.
6. Keep the old Expo files until the Flutter project is successfully built and tested. Then archive/remove the old React Native files in a separate cleanup commit.

Recommended initial repository layout:
```
Karthik_NYC_Tour/
  flutter_app/
    pubspec.yaml
    README.md
    lib/
      main.dart
      data/
      screens/
    assets/
      places.json
```
If uploaded under `flutter_app/`, run Flutter commands from that directory.
