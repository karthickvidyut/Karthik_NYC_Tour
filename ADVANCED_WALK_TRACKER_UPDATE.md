# Advanced Live Walking Tracker update

## Added
- Live GPS position on the existing Flutter/OpenStreetMap map.
- Actual walked GPS trail, separate from the planned pedestrian route.
- Start, pause, resume, and finish controls.
- Distance walked, elapsed duration, and average speed.
- GPS accuracy filtering and rejection of implausible GPS jumps.
- Finished sessions saved locally on the device (latest 30 sessions).
- Location permission prompts and GPS-enabled check.

## Files changed
- flutter_app/lib/tour_screens.dart
- flutter_app/pubspec.yaml

## Important limitations
- Keep the tracker screen open while walking. This update does not claim background tracking when the screen is closed.
- Steps are not counted; no pedometer plugin is installed.
- Live tracking needs Android location permission and device GPS.
- Planned route calculation remains separate and still depends on the existing routing service and internet.
- Flutter analyze, Android build, and on-device GPS testing have not been run in this environment.
