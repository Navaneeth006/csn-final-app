# CSN.Live mobile app

This directory contains the Flutter project for Android and iOS. The workspace root is `C:\Users\2211n\Desktop\firebase`; local release files are in `../dist/`.

## What the app does

CSN.Live presents club and event listings, supports Admin/Club staff accounts, and connects staff to camera feeds from a QR label. Firebase Authentication, Firestore and Storage continue to handle accounts, clubs, events and images. RTSP video and recordings are processed on the phone; recordings are not uploaded to Firebase.

Camera labels include the camera name, RTSP/RTSPS/RTMP/HTTP stream address, optional OBS browser overlay URL, overlay size and watermark setting. Treat QR labels as private if the stream address contains credentials. The scanner supports the camera and QR image picker.

## Camera and recording

- Native Android playback uses LibVLC. It tries the camera's automatic transport, then RTSP/TCP with hardware decoding, then RTSP/TCP with software decoding.
- The overlay uses a separate browser view and is captured at 5 fps for saved video. It can render even when the RTSP picture is not ready, so overlay visibility alone is not proof of camera video.
- Overlay frame capture preserves aspect ratio while downscaling large views; iOS capture is capped to 1280 points to reduce frame size. Overlay page/navigation failures show a readable error and **Reload overlay** on both Android and iOS; iOS includes the HTTP status code and does not capture frames until the page has loaded. Recording waits for a first captured overlay frame and fails clearly if a configured overlay produced no frames instead of silently saving a video without the overlay.
- LIVE requires a LibVLC video output. The latest fix accepts `videoOutputPending`; native Android sends it only after a positive LibVLC output count, and iOS sends it only when `hasVideoOut` is true, even when track dimensions are pending. It keeps the default aspect ratio until dimensions arrive and enables the record button. `Playing` by itself is not enough.
- Android (`RtspPlayerPlatformView.kt`) and iOS (`ios/Runner/AppDelegate.swift`, MobileVLCKit 3.7.5) use the same player rules: select the first video track when playback starts, emit `videoOutput`, `videoOutputPending` and `videoOutputLost`, add `:rtsp-tcp` for TCP retries and `:avcodec-hw=none` for the software-decoder retry, and use a 1200 ms network cache. The shared Dart code handles the rest on both platforms.
- Press **Record video** after the camera is LIVE and any configured overlay is ready. LibVLC writes the camera source under the app's Documents `recordings/session_<time>/camera/` directory. On stop, FFmpeg combines camera video, captured overlay frames and the optional watermark into an MP4. The MP4 stays in the app's session folder and is copied to Android MediaStore at `Pictures/CSN.Live`, visible in gallery and file-browsing apps. Android uses a foreground recording service and stops recording at 60 minutes.
- The app verifies that the source exists and is non-empty. Android composes the final MP4 using H.264 via MediaCodec; before gallery save or success, FFprobe checks the video track and dimensions and FFmpeg decodes the first frame. This catches unusable output that a file-size check misses. Test start, stop, composition, gallery save, share and playback on the real camera/device before relying on the workflow.
- The Recordings library shows only final `CSNLive_*.mp4` files and provides **Share recording** and **Save a copy to gallery** actions. The gallery copy is also attempted automatically when recording is finished.

## Fix history

- Fixed Android release crash caused by R8 removing LibVLC's `IMedia$Slave` JNI interface; LibVLC types are kept by the release rules.
- Fixed scanner handoff/lifecycle so scanning does not immediately close the app. Invalid QR data shows help and retry; QR images can be selected from Photos.
- Added a Back button to stop and cancel the QR scanner safely.
- Fixed false LIVE state: LibVLC's Playing event did not prove that a picture existed.
- The next issue was a false OFFLINE state when the camera image was visible but LibVLC had a positive video output and did not yet expose track width/height. The app now accepts `videoOutputPending` as LIVE, clears the error, cancels fallback attempts, and enables recording while retaining its default aspect ratio.
- Recording checks source and final MP4 file size and reports failures through the on-device log.

## Current local APK

Build 2019 was compiled from this source with H.264 recording, the recordings grid/multi-select actions, and safer MP4 finalization:

- `../dist/csn-live-release-arm64-build2019.apk`
- `../dist/csn-live-release-arm64-build2019.apk.sha256`
- SHA-256: `0DA060EA203615580F04176DCF9CBC1BC817FB4709A5E703F141BADD04D557D0`

Flutter analysis reports no issues. The current GitHub release is [android-18](https://github.com/Navaneeth006/csn-final-app/releases/tag/android-18). Build 2019 adds stable-source waiting, atomic MP4 publishing, gallery failure handling, and asynchronous file metadata reads and is pending its GitHub release. Physical-device recording, overlay composition, share, and saved-file playback tests are outstanding.

## Current iOS build

The iOS player and overlay fixes from the Android 16 release are in this source (commit `edf1451`). The GitHub iOS compile check passed. The unsigned IPA is published as GitHub release [ios-12](https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-12) (tag `ios-12` at `b55e406`, run 52256598099, 28 Dec 2026):

- Release files: `csn-live-unsigned.ipa`, `IOS_INSTALL_STEPS.txt`, `SHA256SUMS.txt`
- Local copy: `../dist/ios-build/release-ios-12/csn-live-unsigned.ipa`
- SHA-256: `d315ffb0b0b9d7c3f5045c156d56f06f3df6bcf3f6abb4a5acf44d121fc24146`

It is not signed by Apple. Sign and install it from Windows with Sideloadly or AltStore and a free Apple ID. A signed build and the full device test need the MacBook with Xcode.

## Source map

| Path | Purpose |
| --- | --- |
| `lib/main.dart` | Camera view, scanner, playback, overlay recording and saved-video library |
| `lib/camera_config.dart` | QR payload and camera address handling |
| `lib/crash_log.dart` | Sanitized on-device diagnostics |
| `lib/csn_live_app.dart` | Club/event screens and staff workflows |
| `lib/csn_firebase_backend.dart` | Firebase client operations |
| `android/app/src/main/kotlin/com/csnlive/csn_live/RtspPlayerPlatformView.kt` | Android LibVLC playback and camera recording |
| `android/app/src/main/kotlin/com/csnlive/csn_live/RecordingLimitService.kt` | Android foreground recording service |
| `firebase/` | Firestore and Storage rules |
| `docs/DEVICE_TEST_PLAN.md` | Physical-device checks for camera, overlay and recording |
| `docs/STORE_RELEASE_CHECKLIST.md` | Android/iOS store checks |

## Build

Run from this directory. The command uses the existing local Firebase client values:

```powershell
flutter pub get
flutter analyze --no-pub
flutter build apk --release --split-per-abi --target-platform android-arm64 --dart-define-from-file=firebase_defines.json --build-number 21
```

See `FIREBASE_SETUP.md`, `docs/DEVICE_TEST_PLAN.md`, `docs/IOS_BUILD_HANDOFF.md`, and the workspace-root `DOWNLOAD_BUILDS.md` for setup, test and release details.
