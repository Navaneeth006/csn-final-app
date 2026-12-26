# CSN.Live — mobile application

## Product goal

CSN.Live is a public directory and live-event app for clubs. People browse club
pages and event posters without signing in. An Admin manages clubs and all events.
Each Club account manages its own club profile and events. The app has no player
profiles, player rankings or score entry.

The camera workflow lets an authorized staff member scan a camera QR label, open
its RTSP feed, view an optional OBS browser overlay, and record the camera stream
with that overlay composited into the saved video. The app also places the
CSN.Live brand mark in the top-right of recordings when enabled.

## What is in this project

- Flutter mobile project for Android and iOS (package/bundle ID `com.csnlive.app`).
- Dark CSN.Live public UI: Home, Events, Scan, Clubs, Recording Library; the
  scanner is also in the top app bar and sign-in is at top-right.
- Public club search, club pages, event posters, YouTube links, and
  Live/Upcoming/Completed event views.
- Admin/Club forms for club profiles and event publishing.
- Event schedule mode: start and end time set Upcoming, Live or Completed on every
  device; turn it off to choose a manual status. Times are stored in UTC.
- Camera QR setup: camera name, stream address, optional OBS overlay link and
  overlay scale. QR labels include connection details; keep them private.
- Playback with LibVLC (RTSP, RTSPS, RTMP, RTMPS, HTTP/HTTPS HLS). Recording
  captures the camera stream directly, captures overlay frames, composites them
  with FFmpeg, stops at 60 minutes, and saves the video to the phone gallery.
- Firebase Auth role checks, Firestore real-time club/event reads and writes, and
  Storage image uploads. Rules and role helpers are in this package.
- Public screens stay available offline from a local cache. Release builds have no
  demo accounts and no sample data.

## Current status

- The app code is ready. The owner's Firebase project `csn-live-app-32bf0` is
  live on Blaze: Auth, Firestore and Cloud Storage are set up and the client
  values are in `firebase_defines.json`.
- Android signed build and iOS compile check run on GitHub Actions.
- Scanner crash fixed (26 Dec 2026): `mobile_scanner` 7.5.1, own camera
  controller, stop before close, error panel with **Try again**.
- Scanner help and app log (26 Dec 2026): a wrong QR keeps the scan page open
  and shows help (same Wi-Fi, try again, contact CSN.Live support). The camera
  error panel has **Try again** and **Send app log**. Failed screens show a
  friendly error view. `lib/crash_log.dart` writes app errors and scanner steps
  to `csn_live_crash_log.txt` on the phone.
- Event save fix (26 Dec 2026): the Add/Edit event form checks the title
  (required, 160 characters or fewer) and the club before it saves. A refused
  event shows a clear sign-in message, does not stay in the list, and its raw
  error goes to the app log.
- A signed iOS build needs the paid Apple Developer Program and the four iOS
  repository secrets. No store upload has happened yet.
- No physical-device test has been run yet. See `docs/DEVICE_TEST_PLAN.md`.
- To work on a MacBook, follow `docs/RUN_ON_MAC.md`.

## File map

| Path | Purpose |
| --- | --- |
| `lib/main.dart` | App entry, player, scanner, recording, overlay capture, library |
| `lib/csn_live_app.dart` | Public club/event UI, sign-in, event scheduling, editors, QR setup |
| `lib/camera_config.dart` | QR payload format and old QR compatibility |
| `lib/crash_log.dart` | App error log file and share button |
| `lib/csn_firebase_backend.dart` | Firebase startup, staff sign-in, Firestore, image uploads |
| `lib/csn_firebase_options.dart` | Build-time Firebase client values |
| `firebase/` | Firestore and Storage security rules |
| `scripts/` | Setup helpers, release helpers, role assignment |
| `docs/` | Store checklist, Play upload steps, privacy template, Mac guide, iOS handoff, test plan |
| `android/`, `ios/` | Platform code, permissions, recording support, store IDs |
| `THIRD_PARTY_NOTICES.md` | Media-library licenses and release-notice steps |

## Build

```bash
flutter pub get
flutter analyze --no-pub
flutter build apk --release --dart-define-from-file=firebase_defines.json
flutter build appbundle --release --dart-define-from-file=firebase_defines.json
```

See `FIREBASE_SETUP.md` for the project values and `docs/STORE_RELEASE_CHECKLIST.md`
for store requirements.
