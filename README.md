# CSN.Live

CSN.Live is a Flutter Android/iOS app for club and event listings, staff access, camera QR setup, RTSP viewing, OBS overlays, and local video recording.

## Project location

- Workspace: `C:\Users\2211n\Desktop\firebase`
- Flutter app: `C:\Users\2211n\Desktop\firebase\csn_live`
- Local release files: `C:\Users\2211n\Desktop\firebase\dist`
- GitHub: [Navaneeth006/csn-final-app](https://github.com/Navaneeth006/csn-final-app)

The Android build described below is a local artifact. It has not been uploaded to GitHub Releases.

## App features

- Public home, clubs, events, posters, event details and YouTube links.
- Staff login with Admin and Club roles; club and event management.
- Firebase Authentication, Cloud Firestore and Cloud Storage for accounts, club/event data, and images. Camera streams and recordings are handled on the phone, not sent through Firebase.
- QR scan from the phone camera or a QR image. A camera label contains a camera name, stream address, optional OBS browser-overlay address, overlay size, and optional CSN.Live watermark setting. Keep camera QR labels private because a stream address may contain credentials.
- A visible Back button to cancel QR scanning, with scanner shutdown before leaving the page.
- A recording library with play, share, and save-to-gallery actions. Recordings auto-copy to the gallery when a recording finishes; the library actions let the user retry that copy or share an existing clip.
- LibVLC playback for RTSP/RTSPS, RTMP/RTMPS and HTTP/HTTPS streams, with automatic transport followed by RTSP/TCP and software-decoder retries.

## Camera and recording workflow

1. Connect the phone to the camera's club Wi-Fi and scan the CSN.Live camera QR.
2. The app opens the camera stream in LibVLC and loads the optional OBS overlay in a separate browser view.
3. The app reports LIVE when LibVLC reports a video output. The video dimensions are used when available; if LibVLC reports an output before dimensions, the app keeps its default aspect ratio and still treats the visible output as live.
4. When an overlay is configured, wait for it to load. Tap **Record video** to record the camera stream through LibVLC and capture overlay frames at 5 fps. Stop the recording to compose the camera, overlay frames, and optional watermark into an MP4 with FFmpeg.
5. The MP4 is retained under the app's Documents `recordings/session_<time>/` folder and copied to Android MediaStore at `Pictures/CSN.Live`, visible from gallery and file-browsing apps. Android also runs a foreground recording service and stops a session at 60 minutes.

A successful recording depends on LibVLC creating a non-empty source file and FFmpeg creating a non-empty final MP4. The app checks both and writes start/finalization failures to its app log. The actual camera, overlay composition, and saved file still need a physical-device test after installing the newest build.

## Scanner, playback and recording fixes

- The old release scanner handoff could terminate Android when R8 removed `org.videolan.libvlc.interfaces.IMedia$Slave`. Android ProGuard rules now keep LibVLC classes and interfaces.
- The scanner now owns its camera lifecycle, stops before handoff, supports QR image selection, and shows retry/help instead of closing on an invalid QR.
- LibVLC's `Playing` event alone does not prove that a video picture is available. Earlier code marked LIVE too soon; later code correctly waited for a video output, but rejected a real output when its video track had no reported width/height. The user's latest log showed `videoOutputPending`, and the screenshot showed the camera image behind the error panel.
- The current update treats `videoOutputPending` as LIVE. Native Android emits that event only after a positive LibVLC output count, even when dimensions are pending. It keeps the default aspect ratio until dimensions arrive, cancels transport retries, and enables the record button. It still does not treat `Playing` alone as video output.
- The Android player attempts to enable the stream's video track when media opens and again after LibVLC enters Playing. Logs include track state and output counts, rate-limit repeated buffering entries, and do not write the camera URL or credentials.
- Recording remains gated until LibVLC reports a video output and, when configured, the overlay finishes loading. The recording path validates the native camera file and final MP4 before reporting success.
- Overlay capture now preserves the WebView's complete aspect ratio when downscaling large screens instead of clipping the right/bottom edge. iOS also caps captured overlay frames to reduce file size. Android and iOS both report overlay load/HTTP errors (the iOS message includes the HTTP status code) and offer **Reload overlay**. iOS does not capture overlay frames until the page has loaded, and a failed load marks the overlay as not ready. The app waits for a first overlay frame before recording and reports an error rather than saving a camera-only MP4 when a configured overlay produced zero frames.
- The recording library filters out native intermediate clips, exposes share and save-to-gallery buttons, and shows a retry screen if its file list cannot load.

## Firebase project

The app uses the existing owner Firebase project `csn-live-app-32bf0`. The app code and build values are in `csn_live/`; the Firebase rules and setup notes are in that folder. This camera/recording work does not change the Firebase backend.

Do not commit Firebase service-account files, Android signing files, iOS profiles/certificates, passwords, or private camera QR labels. Keep build values in the existing local `firebase_defines.json` and repository secrets as configured.

## Project map

| Location | Contents |
| --- | --- |
| `csn_live/lib/main.dart` | Scanner, camera page, LibVLC channels, overlay capture, recording/composition and library UI |
| `csn_live/lib/camera_config.dart` | QR payload parsing and camera address validation |
| `csn_live/lib/crash_log.dart` | On-device diagnostic log and share action |
| `csn_live/lib/csn_live_app.dart` | Club/event UI, sign-in and management screens |
| `csn_live/lib/csn_firebase_backend.dart` | Firebase auth, Firestore and Storage operations |
| `csn_live/android/app/src/main/kotlin/.../RtspPlayerPlatformView.kt` | Native Android LibVLC playback, video-output events and native recording |
| `csn_live/android/app/src/main/kotlin/.../RecordingLimitService.kt` | Android foreground recording service and 60-minute limit |
| `csn_live/firebase/` | Firestore and Storage rules |
| `csn_live/docs/` | Store checklist, device test plan and iOS handoff |
| `.github/workflows/` | Android/iOS build workflows |
| `dist/` | Local APKs, checksums and private build handoff files; ignored by Git |

## Build Android

Run from `csn_live/` on a machine with Flutter, Android SDK and the project's local Firebase build values:

```powershell
flutter pub get
flutter analyze --no-pub
flutter build apk --release --split-per-abi --target-platform android-arm64 --dart-define-from-file=firebase_defines.json --build-number 21
```

Flutter writes the arm64 APK under `csn_live/build/app/outputs/flutter-apk/`. The deliverable is copied to `dist/` with a neighboring SHA-256 file. Use `DOWNLOAD_BUILDS.md` for the GitHub Actions artifact workflows.

## Current release and test status

- Local Android build 2018 contains the H.264 recording fix and the new grid library with multi-select share/delete and an in-app recording safety guide. Android final recordings encode as H.264 MP4 and are probed and frame-decoded before gallery save or success.
- The user reports that the camera image is visible, while the app incorrectly marked it offline when dimensions were pending. Build 21 changes that status rule. A physical phone check of the record button, start/stop, overlay composition, gallery save, share action, and playback of the saved MP4 is still required.
- Android signed APK, AAB, checksum and Play Store package are published from the existing GitHub Actions workflow when an `android-*` release tag is pushed.
- Latest signed GitHub Android release: [android-17](https://github.com/Navaneeth006/csn-final-app/releases/tag/android-17). It contains the H.264 recording fix. Build 2018 adds the library grid and safety guide and is waiting for its signed GitHub release. Android version codes are 2000 plus the release run number.
- iOS now has the same player and overlay fixes as Android in `csn_live/ios/Runner/AppDelegate.swift`: it selects the first video track when playback starts, emits `videoOutput`, `videoOutputPending` and `videoOutputLost`, uses the same automatic → RTSP/TCP hardware → RTSP/TCP software retry options (`:rtsp-tcp`, `:avcodec-hw=none`), uses a 1200 ms network cache, and reports overlay load and HTTP errors.
- The iOS compile check passed on GitHub for commit `edf1451` (run 52252470389).
- Latest unsigned GitHub iOS release: [ios-12](https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-12). It has `csn-live-unsigned.ipa`, `IOS_INSTALL_STEPS.txt` and `SHA256SUMS.txt`. The IPA was built from tag `ios-12` (`b55e406`, run 52256598099) with SHA-256 `d315ffb0b0b9d7c3f5045c156d56f06f3df6bcf3f6abb4a5acf44d121fc24146`. It is not signed by Apple. To test on an iPhone from Windows, sign and install it with Sideloadly or AltStore and a free Apple ID. A local copy is at `dist/ios-build/release-ios-12/csn-live-unsigned.ipa`.
- iOS real-phone checks for camera playback, overlay, recording, share, gallery save and playback are still pending, and no new signed IPA exists yet.
- Existing public club/event and Firebase flows were not changed as part of this update.
- `flutter analyze --no-pub` passed for these changes. Android arm64 release build 2018 compiled successfully. The Android phone camera/record/share workflow still needs a physical-device run.

### Current local Android APK

- [Arm64 APK](dist/csn-live-release-arm64-build2018.apk)
- [APK checksum](dist/csn-live-release-arm64-build2018.apk.sha256)
- SHA-256: `FEE40B6576EED9E08FA79A5338DDEA07F9A7ED5D85F54A15B3F366AC7E08C00B`

See `csn_live/README.md`, `csn_live/FIREBASE_SETUP.md`, `csn_live/docs/DEVICE_TEST_PLAN.md`, `TODO_NEXT.md`, and `DOWNLOAD_BUILDS.md` for app-specific setup and follow-up work.
