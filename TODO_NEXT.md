# CSN.Live — what is left to do

Updated: 26 Dec 2026. Full details are in `README.md` and
`csn_live/FIREBASE_SETUP.md`.

## Done (26 Dec 2026, scanner-to-camera recording rebuild)

- **Scanner-to-camera rebuild (commit `e79dfb2`).**
  - Scan page: Wi-Fi note at the top ("Connect to the club Wi-Fi only, then
    scan the camera label."), live camera preview, and a new **Upload QR
    image** button that reads a QR from Photos.
  - After a valid scan the scan page opens the camera page and stays stopped
    underneath it, so the scanner camera and the video player do not start or
    close together. `MobileScanner` no longer handles app lifecycle on its own.
  - Camera page: LibVLC plays the RTSP feed (same idea as VLC), the OBS
    browser overlay sits on top, and **Record video** waits for the overlay to
    load before it unlocks. Overlay frames are captured at 5 fps. FFmpeg joins
    camera + overlay + logo into one MP4 and saves it on the phone (CSN.Live
    album and the Recordings list). The recording is the camera video with the
    overlay in it, not a screen recording.
  - Release crash fixed: R8 removed `org.videolan.libvlc.interfaces.IMedia$Slave`
    and LibVLC JNI closed the app. New `csn_live/android/app/proguard-rules.pro`
    keeps `org.videolan.libvlc.**`; release builds now run R8 with that rule.
  - The player code presents a feed error and retry when the stream connection
    times out, and only enables recording after the feed is live and the
    overlay has loaded. Post-fix device confirmation is still needed.
  - Emulator evidence: the pre-keep-rule APK closed after QR selection. Android
    logs showed `FindClass(...IMedia$Slave) failed` followed by
    `System.exit(1)`. The rebuilt signed APK now contains `IMedia$Slave`; the
    ADB connection became unavailable before I could repeat the full QR-to-feed
    check with that APK.
  - `flutter analyze --no-pub` passes; 6 unit tests pass.
  - Builds for commit `e79dfb2` (26 Dec 2026): Android signed run `51986113584`
    passed → release `android-14`:
    `https://github.com/Navaneeth006/csn-final-app/releases/tag/android-14`;
    iOS unsigned run `51986119130` passed → release `ios-11`:
    `https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-11`;
    iOS build check run `51985981848` passed.
  - Local signed arm64 APK (version code 2015):
    `dist/csn-live-release-arm64-build15.apk`.
  - Still to test end to end: the post-fix QR flow on an emulator, then a real
    phone with a real camera on club Wi-Fi, overlay sync and the saved file.

## Done (26 Dec 2026, event save fix)

- **Event save fix (commit `33a6614`).** Live checks of the owner project
  showed the Firestore rules and the accounts are correct: an admin event
  create and merge update pass, and the accounts `admin@csnlive.app` (admin),
  `ksa@gmail.com` and `csn@gmail.com` (club logins) have claims that match
  their clubs. The app side is now safer:
  - the Add/Edit event form checks the data before it writes: title is
    required and must be 160 characters or fewer, the club must exist, and
    the end time must be after the start time. A bad title no longer reaches
    Firestore, where the rules answer with "permission denied";
  - a refused event shows a clear message: sign out, then sign in as the
    Admin or as the club for this event;
  - a refused new event is removed from the list again (before, it stayed on
    the phone until the next cloud update);
  - the raw error is written to the app log (`CrashLog.record('event save', ...)`).
- Two edits that were already uncommitted in `csn_live/lib/csn_live_app.dart`
  (club delete removes the login first) went into this commit. The uncommitted
  `csn_live/ios/Runner/AppDelegate.swift` recording-result edit was left out of
  the commit and out of the build.
- Builds for commit `33a6614` (26 Dec 2026): Android signed run `51925173569`
  passed → release `android-11`:
  `https://github.com/Navaneeth006/csn-final-app/releases/tag/android-11`;
  iOS unsigned run `51925178126` passed → release `ios-8`:
  `https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-8`;
  iOS build check run `51925127670` started on the same push.

## Done (26 Dec 2026, later)

- **Scanner help and app crash log (commit `23123e8`).**
  - New `csn_live/lib/crash_log.dart` writes app errors and scanner steps to
    `csn_live_crash_log.txt` on the phone (max 64 KB). `CrashLog.share()` opens
    the share sheet. **Send app log** uses it.
  - `main()` starts the log, catches Flutter and async errors, and sets
    `ErrorWidget.builder` to `AppErrorView`: a friendly screen that says to go
    back, try again, use the same Wi-Fi, contact CSN.Live support, and has
    **Send app log to support**.
  - `QrScannerPage`: a wrong QR keeps the page open and shows a fixed help note
    (same Wi-Fi, try again, contact CSN.Live support). A camera start error
    shows a note too. The scanner error panel has **Try again** and **Send app
    log**. Step lines are written for page open/close, camera start/stop, wrong
    QR, valid QR and Try again.
  - `CameraPage`: the error panel has **Try again** (reconnects the player), the
    same-Wi-Fi and support line, and **Send app log**.
  - A native camera crash still kills the app before Dart writes. The last
    scanner steps stay in the file. For a native crash use `adb logcat`
    (Android) or the iPhone Analytics Data `.ips` file.
  - `flutter analyze --no-pub` passes.
  - Builds for commit `23123e8` (26 Dec 2026): Android signed build run
    `51919859580` passed → release `android-10`:
    `https://github.com/Navaneeth006/csn-final-app/releases/tag/android-10`;
    iOS unsigned run `51919863113` passed → release `ios-7`:
    `https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-7`;
    iOS build check run `51919795614` passed.

## Done (26 Dec 2026)

- **Scanner crash fixed.** `mobile_scanner` is now **7.5.1**. Version 7.5.0 had
  known crashes when the camera starts or closes (Android: camera list crash,
  stop while loading, dispose during start; iOS: watchdog kill on stop and
  "No active stream to cancel"). The scan page (`QrScannerPage` in
  `csn_live/lib/main.dart`) now:
  - has its own `MobileScannerController` and stops the camera before it closes;
  - reads only QR codes (`BarcodeFormat.qrCode`);
  - shows an error panel with **Try again** if the camera cannot open;
  - shows the wrong-QR message at most once every 2 seconds;
  - handles app pause/resume safely.
- `flutter pub get` and `flutter analyze --no-pub` pass with 7.5.1.
- Builds for commit `57d6a0c` (26 Dec 2026) all passed:
  - Android signed build run `51912152457` → release `android-9`:
    `https://github.com/Navaneeth006/csn-final-app/releases/tag/android-9`.
  - iOS build check run `51912142706` → passed.
  - iOS unsigned run `51912155605` → release `ios-6`:
    `https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-6`.
- The release links in `README.md`, `START_HERE.md`, `AI_SESSION_NOTES.md`,
  `csn_live/FIREBASE_SETUP.md`, `csn_live/docs/IOS_BUILD_HANDOFF.md` and
  `csn_live/docs/STORE_RELEASE_CHECKLIST.md` point to `android-9` and `ios-6`
  (newer releases `android-10` and `ios-7` are linked in the later section).
- `csn_live/docs/RUN_ON_MAC.md` and `csn_live/docs/DEVICE_TEST_PLAN.md` are
  updated for the MacBook and the new scanner behaviour.

## Done earlier (25 Dec 2026)

- Cloud Functions `setClubLogin` and `deleteClubLogin` are live in `us-central1`
  (Node.js 22). Only the admin role can call them.
- Admin panel: **Add club** saves the club and creates its login in one step.
  Edit a club to set a new login password. Delete a club also removes its login.
- Sign-in screen: email check, password check, **Forgot password?** reset link.
- Events with **Auto update event status** on change from Upcoming to Live to
  Completed by start and end times. Screens refresh every 30 seconds.
- The **Open-source licenses** button is removed from Account access.
- Club delete crash fixed (event IDs are copied before the delete loop).
- Google sign-in is OFF. Firebase Auth has only Email/Password on.
- Android release `android-8` (commit `46d7e4c`):
  `https://github.com/Navaneeth006/csn-final-app/releases/tag/android-8`.

## 1. Install the scanner-fix builds on the phones

1. Android: download `csn-live-release-arm64.apk` from release `android-10`
   (`https://github.com/Navaneeth006/csn-final-app/releases/tag/android-10`) and
   install it. Open the scanner and scan a camera QR.
2. iPhone: download `csn-live-unsigned.ipa` from release `ios-7`
   (`https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-7`), sign it
   with Sideloadly or AltStore (free Apple ID), and run the same scanner test.
   Or run the app from the MacBook (section 2).
3. If the scanner still stops, open the app again and tap **Send app log** on
   the error panel, or copy the error from `flutter run` or `adb logcat`.

## 2. Run the app on the MacBook (iOS work)

1. Clone the repo on the Mac:
   `git clone https://github.com/Navaneeth006/csn-final-app.git`
   (or `git pull` if it is already there).
2. Install Xcode, Flutter 3.44.2 (or newer) and CocoaPods.
3. In Terminal:
   ```bash
   cd csn-final-app/csn_live
   flutter pub get
   cd ios && pod install && cd ..
   open ios/Runner.xcworkspace
   ```
4. In Xcode: Runner → Signing & Capabilities → tick **Automatically manage
   signing** → choose your Apple ID Team. Keep the bundle ID `com.csnlive.app`.
5. Run from Terminal:
   ```bash
   flutter run --dart-define-from-file=firebase_defines.json
   ```
6. Use a real iPhone for the QR scanner and camera tests. The simulator has no
   camera. Full guide: `csn_live/docs/RUN_ON_MAC.md`.

## 3. Test on real phones

- Android: install the newest signed APK from Releases. Test:
  - admin sign in;
  - **Add club** with a new login email and password;
  - sign out and sign in as the new club;
  - edit the club event;
  - edit the club and set a new password;
  - **Forgot password?** with a Gmail address;
  - delete the club (its login must stop working);
  - set an event to start in 2 minutes and check it turns Live, then Completed;
  - open the scanner, scan a camera QR, check the live view opens and the app
    does not crash; scan a wrong QR and check the message.
- iPhone: run from the MacBook, or sign the newest unsigned `.ipa` with
  Sideloadly or AltStore and a free Apple ID. Run the same tests.
- Plan: `csn_live/docs/DEVICE_TEST_PLAN.md`.

## 4. Passwords and emails

- Seed emails `admin@csnlive.app`, `redtable@csnlive.app`, `citycues@csnlive.app`
  have no inbox. **Forgot password?** works only with a real inbox (for example
  Gmail). For club accounts the admin can set a new password in the admin panel.
  For the admin account use **Forgot password?** with a real inbox, or Firebase
  Console > Authentication.
- Change the three seed passwords before real use and update the private handoff
  file (`dist/owner-handoff-accounts.txt`).

## 5. Store publishing (needs owner accounts)

- Google Play Console ($25): upload the AAB from the newest `android-*` release
  (`android-play-upload.zip`). Add listing text and screenshots, Play Data
  safety, privacy policy URL and support URL. New personal accounts need a
  closed test with 12 testers for 14 days.
- App Store: paid Apple Developer Program ($99/yr). Add Team ID and four iOS
  secrets (`IOS_CERTIFICATE_BASE64`, `IOS_CERTIFICATE_PASSWORD`,
  `IOS_PROVISIONING_PROFILE_BASE64`, `APPLE_TEAM_ID`), run
  `.github/workflows/ios-ipa.yml`, then TestFlight and App Store Connect.
- Host the privacy policy (template:
  `csn_live/docs/PRIVACY_POLICY_TEMPLATE.md`) and add support email and URL.
- Listing draft: `csn_live/docs/STORE_LISTING_DRAFT.md`.

## 6. Optional cleanup

- `dist/README.md` has old test logins; delete or update it (it is ignored by
  git).
- `tools-tmp/` helper scripts are ignored by git; they are safe to keep.
- `firebase functions:artifacts:setpolicy` can add a cleanup policy for old
  function images (small bill saving). Or deploy with
  `firebase deploy --only functions --force`.
