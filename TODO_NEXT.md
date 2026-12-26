# CSN.Live — what is left to do

Updated: 26 Dec 2026. Full details are in `README.md` and
`csn_live/FIREBASE_SETUP.md`.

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
  `csn_live/docs/STORE_RELEASE_CHECKLIST.md` point to `android-9` and `ios-6`.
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

1. Android: download `csn-live-release-arm64.apk` from release `android-9`
   (`https://github.com/Navaneeth006/csn-final-app/releases/tag/android-9`) and
   install it. Open the scanner and scan a camera QR.
2. iPhone: download `csn-live-unsigned.ipa` from release `ios-6`
   (`https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-6`), sign it
   with Sideloadly or AltStore (free Apple ID), and run the same scanner test.
   Or run the app from the MacBook (section 2).
3. If the scanner still stops, copy the error from `flutter run` or `adb logcat`.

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
