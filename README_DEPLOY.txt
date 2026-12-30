KARTHIK NYC TOUR — V3 IMPLEMENTATION PACKAGE

This is source code for the Android-first app matching the four-screen design direction:
- Home dashboard with NYC symbol and feature tiles
- Nearby attraction finder: choose a start place, find all catalogue attractions within 2 miles, order them with an offline nearest-next-stop heuristic
- Connected itinerary with estimated leg miles/minutes and Google Maps handoff for real pedestrian directions
- Offline rule-based NYC assistant with text input, Android speech recognition input and text-to-speech output
- Saved/visited places retained locally
- Android launcher icon source and Codemagic generation step

Files to update in GitHub:
1. Replace flutter_app/lib/main.dart
2. Add flutter_app/lib/tour_screens.dart
3. Replace flutter_app/pubspec.yaml
4. Replace repository-root codemagic.yaml
5. Add flutter_app/assets/images/nyc_app_icon.png

The four additional start locations (Port Authority, Vessel, Oculus, Rockefeller Center) are injected into the in-memory place list by main.dart; existing assets/places.json is not overwritten.

Deployment:
- Commit the files to the main branch.
- In Codemagic, select Karthik NYC Tour > android-apk > Start new build.
- Wait for Build release APK and Publishing to complete.
- Open Artifacts and download the APK.

Important accuracy/cost notes:
- The assistant is offline, rule-based retrieval over bundled place records; it is not a cloud LLM and has no AI API charge.
- Speech-to-text uses Android's installed speech recognition service. The app requests on-device recognition (no cloud fallback); the phone must support it and have the English offline speech pack installed. Text-to-speech uses the installed Android voice engine. Text-to-speech uses the installed Android voice engine.
- Nearby radius uses straight-line distance. Leg miles/time are estimates (straight-line × 1.25, 3 mph), not real pedestrian routing. Google Maps calculates the real street route after a leg is opened.
- Food stops include a small curated offline starter list of New York food/market venues; they are not live restaurant discovery and do not show current hours.
- The connected polyline is a visual connector, not a turn-by-turn road path.
- This package has not yet been compiled or installed on a device. A successful Codemagic build and phone test are still required.
