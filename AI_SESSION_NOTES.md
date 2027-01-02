# CSN.Live — session notes

Updated: 26 Dec 2026

## Live now (owner account)

- Firebase project `csn-live-app-32bf0` (display `csn-live-app`) in
  `cuesportsnetworklive@gmail.com`. Blaze plan is on.
- Firebase CLI on this PC is logged in as the owner account.
- Android app, iOS app `com.csnlive.app` and Default Web App registered; upload
  key SHA-1/SHA-256 added to the Android app.
- Firestore `(default)` in `asia-south1`; Firestore rules deployed.
- Email/Password sign-in enabled with `firebase deploy --only auth`.
- Cloud Storage default bucket `csn-live-app-32bf0.firebasestorage.app` in
  `asia-south1`; Storage rules deployed. Upload, role checks and public read tested.
- Three staff users with claims, two clubs, three events created; sign-in verified.
- `firebase_defines.json` and `.firebaserc` point to the owner project.

## Admin club logins (25 Dec 2026)

- Cloud Functions `setClubLogin` and `deleteClubLogin` deployed to
  `csn-live-app-32bf0` in `us-central1` (Node.js 22), source `csn_live/functions/`.
  Only the `admin` claim can call them.
- Admin panel: **Add club** saves the club and creates its login (email, password,
  `clubId` claim) in one step. Edit a club and fill **New login password** to
  reset it. Delete club also deletes its login.
- Sign-in screen: email format check, password check, **Forgot password?** reset
  email. The **Open-source licenses** button is removed from Account access.
- Event status with **Auto update event status** on changes by start/end time;
  list and detail screens refresh every 30 seconds.
- Google sign-in is off in Firebase Auth (only Email/Password).
- Club delete bug fixed: event IDs are copied before the delete loop.

## Event save fix (26 Dec 2026, commit `33a6614`)

- User report: adding an event shows a Firestore permission-denied error.
- Live checks on the owner project `csn-live-app-32bf0`:
  - deployed `cloud.firestore` and Storage rules match the repo;
  - an admin event create, merge-set create and merge update via the REST API
    all pass (test docs were deleted after the test);
  - admin token has `admin: true`; `ksa@gmail.com` → `clubId: club_1798223265638`
    (club KSA exists); `csn@gmail.com` → `clubId: club_1798223323611` (club csn
    exists). The old seed logins `redtable@` and `citycues@` no longer exist;
  - the `events` collection was empty, so no event had saved yet.
- Cause could not be reproduced on the server. With the rules, an event is
  refused when its data is not valid: empty title, title over 160 characters,
  a wrong `status`/`kind`, or a club that is not the caller's club. An empty
  title was easy to send because the event form did not check it.
- App fix in `csn_live/lib/csn_live_app.dart`:
  - the event form checks title (required, 1..160 characters) and club before
    it closes; clear messages for both;
  - `friendlySaveError` maps `permission-denied` to a clear sign-out/sign-in
    message, and other common codes to plain text;
  - `editEvent` rolls back a refused new event with
    `store.discardNewEvent(r)` and writes the raw error to the crash log
    (`CrashLog.record('event save', ...)`);
  - an existing uncommitted edit in the same file (club delete removes the
    login first) went into the commit. `ios/Runner/AppDelegate.swift`
    (recording result) is still uncommitted and not in the build.
- `flutter analyze --no-pub` passes. Builds for commit `33a6614`: Android
  signed run `51925173569` passed → release `android-11`; iOS unsigned run
  `51925178126` passed → release `ios-8`; iOS build check run `51925127670`
  started on the same push.
- Test storage object and test event docs made during the checks were deleted.

## Scanner help + app crash log (26 Dec 2026, commit `23123e8`)

- New `csn_live/lib/crash_log.dart`: writes app errors (Flutter errors, async
  errors, startup errors) and short step lines to
  `<app support dir>/csn_live_crash_log.txt` on the phone, capped at 64 KB.
  `CrashLog.share()` opens the phone share sheet with the log text.
- `main()` now calls `CrashLog.init()`, wraps Firebase start-up, and sets
  `ErrorWidget.builder` to `AppErrorView`: a friendly screen that says to go
  back, try again, use the same Wi-Fi, contact CSN.Live support, and has a
  **Send app log to support** button.
- `QrScannerPage`: a wrong QR now shows a fixed inline help note (no snackbar)
  with the same-Wi-Fi and support text and keeps the page open. Camera start
  errors also show an inline note. The scanner error panel text has the same
  help and the panel has **Try again** and **Send app log**. Step lines are
  written for page open/close, camera start/stop, wrong QR, valid QR and Try
  again.
- `CameraPage`: the error panel has **Try again** (calls
  `RtspPlayerViewState.reconnect()`), the fixed same-Wi-Fi and support line, and
  **Send app log**. Stream errors are written to the log. The panel is inside a
  `Flexible` + scroll view so it does not overflow on small screens.
- A native camera crash still kills the app before Dart can write. The last
  trace lines stay in the file. For a native crash use `adb logcat` (Android) or
  the iPhone Analytics Data `.ips` file.
- `flutter analyze --no-pub` passes.
- Builds for commit `23123e8` (26 Dec 2026): Android signed build run
  `51919859580` passed → release `android-10`; iOS unsigned run `51919863113`
  passed → release `ios-7`; iOS build check run `51919795614` passed.
- Latest releases: `android-10`, `ios-7` (both have the scanner help and app
  log). Earlier: `android-9`, `ios-6`.
- Docs updated: `README.md`, `START_HERE.md`, `TODO_NEXT.md`, this file,
  `csn_live/README.md`, `csn_live/FIREBASE_SETUP.md`,
  `csn_live/docs/DEVICE_TEST_PLAN.md`,
  `csn_live/docs/STORE_RELEASE_CHECKLIST.md`,
  `csn_live/docs/IOS_BUILD_HANDOFF.md`.

## Scanner crash fix (26 Dec 2026)

- User reported: the app crashes when the scanner opens and a generated camera
  QR is scanned.
- Root cause: `mobile_scanner` **7.5.0** had known crash bugs in the plugin:
  - Android: crash when listing cameras in `start()` (#1873), stopping or
    disposing the scanner while CameraX is still loading (#1886), stop during a
    pending start.
  - iOS: `releaseCamera()` called `stopRunning()` on the main thread, so iOS
    could kill the app (watchdog, #1870); events stream recreated on `stop()`
    caused a fatal "No active stream to cancel" (#1871).
  All fixed in **7.5.1** (pub.dev, 11 Dec 2026).
- Fix: `mobile_scanner: ^7.5.1` in `csn_live/pubspec.yaml` and
  `pubspec.lock` (7.5.1). `QrScannerPage` in `csn_live/lib/main.dart` now uses
  its own `MobileScannerController`, reads only QR codes, stops the camera
  before it pops, handles app pause/resume, has an error panel with **Try
  again**, and throttles the wrong-QR snackbar.
- `flutter pub get` and `flutter analyze --no-pub` pass.
- Builds for commit `57d6a0c` (26 Dec 2026) all passed:
  - Android signed build run `51912152457` → release `android-9`;
  - iOS build check run `51912142706` → passed;
  - iOS unsigned run `51912155605` → release `ios-6`.
- Latest releases: `android-9`, `ios-6` (both have the scanner fix).
  Earlier: `android-8`, `ios-5`.
- Docs updated: `README.md`, `START_HERE.md`, `TODO_NEXT.md`, this file,
  `csn_live/README.md`, `csn_live/docs/RUN_ON_MAC.md`,
  `csn_live/docs/DEVICE_TEST_PLAN.md`.
- Next: user will pull the repo on a MacBook and run the iOS app there. See
  `csn_live/docs/RUN_ON_MAC.md`.

## Builds (25 Dec 2026)

- Commit `46d7e4c` calls the two functions over HTTPS instead of the
  `cloud_functions` plugin (the plugin needed a newer iOS Firebase SDK than
  `firebase_storage` allows, which broke the iOS build).
- Android run `51793314161` passed → release `android-8`. iOS check
  `51793283063` passed. iOS unsigned run `51905045817` passed → release
  `ios-5`. Releases at that time: `android-8`, `ios-5`. Task list:
  `TODO_NEXT.md`.

## Scanner-to-camera recording rebuild (26 Dec 2026, commit `e79dfb2`)

- Request: rebuild the scanner-to-recording flow and ship an APK that works.
- `QrScannerPage` now opens `CameraPage` itself and stays stopped underneath
  it (it used to close the scanner at the same time the video player surface
  started). `MobileScanner` runs with `useAppLifecycleState: false` because
  the page manages start/stop itself. A new **Upload QR image** button reads a
  QR from Photos. The Wi-Fi note is at the top of the scan page.
- `CameraPage` waits for the OBS overlay to load (`onReady`) before recording
  unlocks. Overlay frames are captured at 5 fps on Android and iOS
  (0.2 s timer, one capture at a time on iOS). Recording order: start overlay
  capture, start LibVLC camera recording, start the Android foreground service.
  FFmpeg joins camera + overlay + logo into one MP4 at 5 fps overlay; the file
  goes to the CSN.Live album and the Recordings list. A failed start stops all
  parts again.
- `RtspPlayerPlatformView.kt`: `stop()` only when playing, network caching
  1200 ms, `connect` catches `Throwable`, sends an error event instead of a
  platform error. `BrowserOverlayPlatformView.kt`: capture refused until the
  page is loaded. `ios/Runner/AppDelegate.swift`: 5 fps overlay timer with one
  snapshot at a time (this also takes the earlier recording-result edit into a
  commit).
- Release crash found on the test emulator and fixed: R8 removed
  `org.videolan.libvlc.interfaces.IMedia$Slave`, so LibVLC JNI called
  `System.exit(1)` and closed the app when the feed opened. Added
  `android/app/proguard-rules.pro` (`-keep class/interface org.videolan.libvlc.**`)
  and turned on R8 in release builds. Verified in the release x86_64 APK:
  `IMedia$Slave` is in `classes.dex`.
- Emulator evidence: the pre-keep-rule release closed after QR selection.
  Android logged `FindClass(org/videolan/libvlc/interfaces/IMedia$Slave)
  failed`, `Can't load vlcjni library`, then `System.exit called, status: 1`.
  After adding the keep rules, I confirmed the signed arm64 APK contains
  `IMedia$Slave` with `apkanalyzer`, and verified the owner's release-key
  certificate. ADB became unavailable before a post-fix full scan-to-feed run,
  so that end-to-end result remains unverified.
- `flutter analyze --no-pub` passes; 6 unit tests pass.
- Local signed arm64 APK (version code 2015, upload key):
  `dist/csn-live-release-arm64-build15.apk` (with `.sha256`).
- Builds for commit `e79dfb2`: Android run `51986113584` passed → release
  `android-14`; iOS unsigned run `51986119130` passed → release `ios-11`; iOS
  build check run `51985981848` passed.
- Docs updated: `README.md`, `START_HERE.md`, `DOWNLOAD_BUILDS.md`,
  `TODO_NEXT.md`, this file, `csn_live/FIREBASE_SETUP.md`,
  `csn_live/docs/IOS_BUILD_HANDOFF.md`,
  `csn_live/docs/STORE_RELEASE_CHECKLIST.md`.
- Not tested on a real phone or a real camera/RTSP source yet. The recording
  result and the overlay sync need a test with a real camera on the club Wi-Fi.
- Not yet verified on the emulator after the LibVLC keep-rule fix: the QR image
  handoff, unavailable-feed message, retry, and scanner return path.
- Note: `pubspec.yaml` now takes `mobile_scanner` from a git commit
  (`698567aaa9bb5946c6377f4ed1a2825eb5ede602`).

## Waiting

- Paid Apple Developer Program for a signed `.ipa`.
- Google Play Console and App Store Connect accounts, store listing details,
  screenshots, privacy policy and support URLs.
- A real-device test. No store upload yet.

## Done earlier

- App cleanup: no password card, no demo sign-in, no sample data in the app.
- Android upload key in `dist/android-upload-key/` (ignored) and in GitHub secrets.
- GitHub workflows: Android signed build (APK + AAB + `android-play-upload.zip`),
  iOS unsigned IPA (builds without signing and publishes the `.ipa`),
  iOS compile check (packs `ios-store-upload.zip`), iOS signed IPA.
- Firebase Functions deploy: `cd csn_live/functions && npm install && cd .. &&
  firebase deploy --only functions --project csn-live-app-32bf0 --force`.
- Release `android-6` published 25 Dec 2026 with the signed arm64 APK, AAB,
  Play Store zip and SHA256SUMS.txt.
- Release `ios-5` published 26 Dec 2026 with the unsigned iOS `.ipa`,
  SHA256SUMS.txt and IOS_INSTALL_STEPS.txt.
- Repo: `https://github.com/Navaneeth006/csn-final-app`.

## Rules

- Never commit keys, keystores, `key.properties`, service-account JSON, profiles or
  passwords. `dist/` and `seed-accounts.local.json` are ignored.
- Do not touch the website project `csnliveweb`.
- Do not publish an APK/AAB built with empty Firebase values.

## RTSP video-track and recording follow-up (27 Dec 2026)

- User report: camera label opens, LibVLC emits Playing and repeated buffering, but the app never reports video output; the overlay can render separately, so overlay visibility alone does not prove RTSP video is decoded.
- Android now explicitly enables/selects a video track both when opening media and after LibVLC enters Playing, when stream tracks are available. Playback logs include `videoTrack` and `videoTracks`; buffering lines are rate limited.
- Recording start/finalize errors are written to the app log. Before success, the app checks the native camera file and composed MP4 exist and are non-empty; the MP4 is still copied to the CSN.Live device gallery album.
- Android arm64 release build 18 compiled. Artifact: `dist/csn-live-release-arm64-build18.apk`; SHA-256: `c91d61ff080f8053f0dd42045fe37b1c0fc78f1e7592e3a5eb4f115c456b18cf`.
- Physical camera, OBS overlay composition and saved-video tests remain outstanding; no camera URL or credentials are recorded in the app log.

## Visible video / disabled record button update (27 Dec 2026)

- User screenshot showed camera picture while the UI remained OFFLINE. Their log contains `videoOutputPending`, followed by transport retries; the old Dart state handler accepted only `videoOutput` and ignored pending dimensions.
- Native code emits `videoOutputPending` only after a positive LibVLC Vout count. Dart now converts that event to `videoOutput`, marks LIVE, clears the error and stops the fallback timer even if output dimensions are missing. The current default aspect ratio remains in use until dimensions arrive, and the recording button can unlock once the overlay is ready.
- Rewrote root `README.md` and `csn_live/README.md` to document project locations, backend boundaries, scanner/player flow, previous scanner crash and false-LIVE fixes, current pending-dimensions fix, recording composition, save paths, build instructions and remaining physical-device checks.
- Android arm64 release build 20 compiled successfully. Artifact: `dist/csn-live-release-arm64-build20.apk`; SHA-256: `23a6e78640e54cbe2dfc1a5433a8ee0349f2d470007f06f95de60d27cc19ba92`.
- Final recording start/stop, overlay composition and saved MP4 playback must still be confirmed on the user's real camera/phone. No camera URLs or credentials are included in diagnostics.

## Overlay, library and scanner usability pass (27 Dec 2026)

- Rewrote root and Flutter-app README files with the project paths, Firebase boundary, camera workflow, recording/storage paths, prior fixes, current build/test state and outstanding physical-device checks.
- Added scanner Back/cancel action that stops the scanner before returning.
- Android overlay capture now scales canvas and bitmap together to preserve the full overlay instead of clipping large views. Android overlay main-page/HTTP failures and iOS navigation failures are surfaced; the camera page offers overlay reload. Capture waits for a first frame and refuses to finalize an overlay-configured session with zero overlay frames.
- iOS overlay frame snapshots are capped at 1280 points to limit stored frame sizes. These Swift changes were not compiled on a Mac in this workspace.
- Recording library lists only final `CSNLive_*.mp4` files, offers share and save-to-gallery actions, and shows retry feedback if loading the library fails. Finishing a recording still automatically copies it to Android MediaStore at `Pictures/CSN.Live` and keeps the app-session file.
- Flutter analyzer: no issues. Existing tests: 6 passed. Android arm64 release build 21 compiled.
- Artifact: `dist/csn-live-release-arm64-build21.apk`; SHA-256: `d3d1cb0f52828f9756c579e796995613c2d8c2c3af59835037314e7690db9199`.
- Need physical-device validation of overlay appearance and composition, record/stop, gallery save, share, and the saved MP4. No store release or GitHub push was done.

## GitHub publication follow-up (27 Dec 2026)

- The reviewed app and documentation changes are committed as `7e04b1d` (`Fix overlay capture and recording library workflow`). The Android workflow version-code fix is `042c052` (`Keep Android release version codes upgradeable`).
- Android release tag `android-16` builds those changes with Android version code 2016. The GitHub Actions release run completed successfully and published the signed arm64 APK, AAB, `android-play-upload.zip`, and `SHA256SUMS.txt` at `https://github.com/Navaneeth006/csn-final-app/releases/tag/android-16`.
- `DOWNLOAD_BUILDS.md`, `START_HERE.md`, root `README.md`, `csn_live/README.md`, and `csn_live/FIREBASE_SETUP.md` now identify `android-16` as the current Android release.
- The iOS compile check passed for the updated source, but this workspace did not produce or publish a new IPA. The existing `ios-11` release is still the latest downloadable iOS artifact.
- Real-device verification of overlay alignment, recording, gallery save, share, and playback remains outstanding. The release build is available for the user to test; no camera or account credentials were committed.

## H.264 recording compatibility fix (2 Jan 2027)

- User reports that Record starts and stops but the saved clip is black or rejected by gallery/share apps. Start/stop toggle behavior itself is working; the failure happens after stop when the camera and overlay are finalized into an MP4.
- Root cause addressed: the Android finalizer used MPEG-4 Part 2 (`mpeg4`) and considered a non-empty output file successful. That did not guarantee a broadly playable video stream.
- Android now encodes the composed output as H.264 using Android MediaCodec and an even-sized `yuv420p` frame. Before gallery save or success UI, FFprobe verifies a video stream and dimensions, then FFmpeg decodes a frame. Errors are surfaced instead of silently registering unusable output.
- Flutter analysis passed. Android arm64 release APK build number 2017 compiled successfully at `dist/csn-live-release-arm64-build2017.apk`; SHA-256: `FEE89C933FD55874B2CACC967295A8CBD4A142286B9D1C1D20C2DF235243F49D`.
- This workspace has no camera feed to validate. A phone test of actual camera content, overlay timing, audio, gallery playback and sharing is still needed. The H.264 source fix was pushed as `7fb61e4` and published in Android release `android-17`.

## Recordings library and safety UX (2 Jan 2027)

- Replaced the linear recordings list with a lazy two-column square grid with a center play affordance and per-video three-dot menu for play, share, save to Gallery and delete.
- Added long-press and toolbar selection, select-all/clear, multi-file share and confirmed multi-delete. Delete removes the app session and its intermediate files; an already saved Gallery copy is explicitly left in place and the dialog says so.
- Added an in-app recording safety sheet: each phone independently connects to the same RTSP URL and records locally; concurrent viewing is limited by camera and Wi-Fi capacity; Android foreground service plus CPU/Wi-Fi locks support screen lock/background; calls/network loss can create gaps; shutdown, force-stop or power loss cannot be guaranteed.
- Expanded `docs/DEVICE_TEST_PLAN.md` with grid actions, multi-phone, Android lock/call, storage and failure checks.
- Flutter analysis passed. Android arm64 build 2018 compiled to `dist/csn-live-release-arm64-build2018.apk`; SHA-256 `FEE40B6576EED9E08FA79A5338DDEA07F9A7ED5D85F54A15B3F366AC7E08C00B`.
- Real-camera and phone interruption tests remain outstanding. Delete applies to CSN.Live's local session; copies in the phone Gallery need to be deleted from the Gallery app.

## Recording finalization and library performance follow-up (2 Jan 2027)

- Before composition, wait for the native LibVLC source file size to remain stable across repeated reads. If it keeps changing, show an error and keep the source session.
- FFmpeg now writes to a hidden staging MP4, verifies the video stream and decodes a frame, then renames the file to its visible `CSNLive_*.mp4` name in the same session directory. Interrupted composition no longer appears as a finished library item.
- Gallery copy is treated as a separate step: a Gallery failure leaves the verified CSN.Live file playable and offers a clear retry from the recordings menu.
- The library loads file metadata asynchronously and caches it in each entry, avoiding synchronous size/date calls while building visible grid tiles.
- Flutter analysis passed; Android arm64 APK build 2019 compiled at `dist/csn-live-release-arm64-build2019.apk`, SHA-256 `0DA060EA203615580F04176DCF9CBC1BC817FB4709A5E703F141BADD04D557D0`.
- Real hardware testing remains required for a live camera, lock screen, calls, gallery playback, multi-phone access and share actions.

## Android 19 release completion (2 Jan 2027)

- Pushed source commit `fefacb6` and tag `android-19`; GitHub Actions Android signed build run 19 completed successfully.
- Verified GitHub release `android-19` contains `csn-live-release-arm64.apk`, `csn-live-release.aab`, `android-play-upload.zip`, and `SHA256SUMS.txt`.
- Updated the root README, app README, start page, Firebase setup and download index to point to Android 19.
- Local build 2019 remains available at `dist/csn-live-release-arm64-build2019.apk` with its neighboring checksum. The CI release assets are signed with the Android upload key.
- The app is built and published, but connected-camera recording, phone sleep/call behavior, multi-device RTSP limits, gallery playback and sharing still require real-device checks.

## Android update analysis (27 Dec 2026, commits `7e04b1d`, `042c052`, `48fc35c`)

- Local branch `final` matches GitHub `final/main` at `48fc35c`. Working tree clean. New GitHub release `android-16` (local signed build 21 APK is in `dist/csn-live-release-arm64-build21.apk`). iOS release is still `ios-11` (no new IPA).
- `7e04b1d` (code + docs):
  - `lib/main.dart`: LIVE now needs a video output. `Playing` alone is not enough; `videoOutputPending` counts as LIVE with default aspect ratio. New `videoOutputLost` event sets OFFLINE. Player retries: auto → RTSP/TCP hardware decode → RTSP/TCP software decode, then a clear error. Logs include track state and output counts, buffering lines rate-limited (5 s).
  - Recording checks: waits for the first overlay frame (2 s), fails with a clear message when an overlay produced zero frames, checks camera source and final MP4 are non-empty, writes start/finalize errors to the app log.
  - Overlay: Android view scales canvas and bitmap to keep the full aspect ratio, reports main-page/HTTP load errors; iOS caps frames at 1280 points and reports navigation errors; camera page adds **Reload overlay**.
  - Scanner: Back button stops the scanner before leaving (`_cancelScan`).
  - Recordings library: lists only non-empty `CSNLive_*.mp4`, adds **Share recording** and **Save a copy to gallery**, shows a **Try again** screen when loading fails.
  - Native Android (`RtspPlayerPlatformView.kt`): selects the video track before play and after Playing, emits `videoOutput`/`videoOutputPending` from the Vout count, `hardwareDecoder` option, video track logging.
- `042c052`: Android workflow uses version code `2000 + run_number` so GitHub builds upgrade local build 21 (android-16 = version code 2016).
- `48fc35c`: docs only (README, app README, START_HERE, DOWNLOAD_BUILDS, FIREBASE_SETUP, this file) point to `android-16`.
- iOS: Swift overlay changes (`AppDelegate.swift`) are in the repo and the iOS compile check passed on CI, but no new IPA was built or published and the Mac compile test is still pending. Real-phone camera/overlay/record/share test is still pending.
