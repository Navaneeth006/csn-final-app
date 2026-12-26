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
