# Karthik NYC Tour (Android + iPhone)

A React Native / Expo starter app for personal NYC sightseeing. It includes 50 attractions, photo thumbnails, category and text search, GPS centering, saved/visited places stored on-device, nearby restaurant search (including Indian restaurants), and walking-only directions opened in Google Maps.

## Important functionality and offline limits
- Attraction records ship inside the app, so names, categories, coordinates and descriptions work offline.
- Attraction photos use Expo Image disk caching and can remain available after they have been viewed/downloaded while online. The first photo load requires internet; this starter does not yet provide a bulk “download all photos” manager.
- Saved and visited lists are stored locally using AsyncStorage.
- Google Maps map tiles and fresh walking directions require internet. Google Maps mobile apps may separately support user-downloaded offline areas, but this app does not control or guarantee those tiles. The app itself is not claiming full offline turn-by-turn navigation.
- Restaurant discovery opens Google Maps search. Live results require internet.
- A Google Maps API key is required for native map tiles in production builds. Do not commit a real key to a public repository.

## Prerequisites
- Node.js LTS (20 or newer recommended)
- Git (optional)
- Android Studio for local Android builds
- Xcode on a Mac for local iPhone builds (iOS native builds cannot be produced on Windows)
- Expo account for EAS cloud builds

## Install and run
1. Install Node.js LTS from https://nodejs.org/.
2. In Terminal, enter the project directory:
   ```bash
   cd nyc-explorer
   npm install
   ```
3. Add a Google Maps API key in `app.json` at `expo.extra.googleMapsApiKey`. Enable Maps SDK for Android and Maps SDK for iOS in Google Cloud, configure billing and restrict the key to this app.
4. Start the development server:
   ```bash
   npx expo start
   ```
   For a native map build, use a development build rather than Expo Go:
   ```bash
   npx expo prebuild
   npx expo run:android
   # on a Mac for iPhone:
   npx expo run:ios
   ```

## Build installable packages with EAS
1. Install EAS CLI: `npm install -g eas-cli`
2. Sign in: `eas login`
3. Configure: `eas build:configure`
4. For Android APK testing, create `eas.json` with:
   ```json
   {"build":{"preview":{"distribution":"internal","android":{"buildType":"apk"}},"production":{"autoIncrement":true}}}
   ```
5. Build Android APK: `eas build --platform android --profile preview`
6. Build iPhone: `eas build --platform ios --profile production` (requires Apple Developer account for device distribution/App Store workflows).

## Current starter scope / next engineering steps
- This is source code, not a signed APK or iOS IPA.
- Add a production-grade bulk offline photo downloader and map/offline-region strategy if full offline map browsing is required.
- Add distance-radius filtering and multi-stop walking route optimization.
- For app-store release, add privacy policy, support contact, app icons, splash screen, accessibility testing, and Google API key restrictions.
- Review attraction opening hours, ticketing, and accessibility before each visit; they can change.
