# CSN.Live

Flutter app for Android and iOS: public club and event pages, staff sign-in,
camera QR scan, RTSP/RTSPS/RTMP/RTMPS/HLS live view, and recording of the camera
stream with an OBS overlay and the CSN.Live logo.

**What is left to do: `TODO_NEXT.md`.**

## Backend

Owner Firebase project: **`csn-live-app-32bf0`** (display name `csn-live-app`),
owner account `cuesportsnetworklive@gmail.com`.

| Part | State |
| --- | --- |
| Auth (Email/Password) | **Live.** Turned on with `firebase deploy --only auth`. Three staff accounts with role claims work. |
| Firestore (`asia-south1`) | **Live.** Rules deployed. Two clubs and three events exist. |
| Cloud Storage (`asia-south1`) | **Live** on Blaze. Default bucket `csn-live-app-32bf0.firebasestorage.app` created. Storage rules deployed. Image uploads and public reads were tested. |
| Firebase APIs | Firestore, Storage, Identity Toolkit and Email/Password are enabled. Google sign-in is off. |
| Cloud Functions (`us-central1`) | **Live.** `setClubLogin` and `deleteClubLogin` (Node.js 22) let the admin create a club login or set a new club password in the app. Source: `csn_live/functions/`. |

See `csn_live/FIREBASE_SETUP.md` for the full setup and helper scripts.

## Folders

| Path | What it is |
| --- | --- |
| `csn_live/` | Flutter app: `lib/`, `android/`, `ios/`, rules, scripts, docs |
| `csn_live/FIREBASE_SETUP.md` | Project values, status, setup steps, helper scripts |
| `csn_live/firebase_defines.json` | The one project file the app build and scripts read |
| `csn_live/firebase.json`, `csn_live/.firebaserc` | Auth providers, rules paths, and default project |
| `csn_live/firebase/` | Firestore and Storage rules |
| `csn_live/scripts/` | Setup and check helpers (`enable-apis`, `auth-status`, `billing-status`, `provision-defaults`, `set-user-role`) |
| `csn_live/docs/` | Store checklist, Play upload steps, Mac/iPhone guide, iOS signing, test plan |
| `.github/workflows/` | Android signed build, iOS unsigned IPA, iOS signed IPA, iOS build check |

## Current state (25 Dec 2026)

- Backend is complete on the owner project: Auth, Firestore, Storage, rules,
  staff accounts and starter data are live. Blaze is on. Only Email/Password
  sign-in is on; Google sign-in is off.
- Cloud Functions `setClubLogin` and `deleteClubLogin` are live in `us-central1`
  (Node.js 22). Tested: create login, `clubId` claim, non-admin blocked,
  password reset, weak password rejected, delete login, reset email request.
- Admin panel: **Add club** saves the club and creates its login in one step.
  Edit a club to set a new login password. **Forgot password?** on the sign-in
  screen sends a reset link. Deleting a club also removes its login. Email and
  new-password rules are checked in the app and in the function.
- Events with **Auto update event status** on change from Upcoming to Live to
  Completed by their start and end times, on the phone clock. No manual step.
  Home, events, club and event detail screens refresh every 30 seconds.
- The **Open-source licenses** button is removed from Account access.
- Club delete bug fixed (event IDs are copied before the delete loop).
- Android upload key and GitHub Actions are ready. Latest Android release:
  `android-8` (arm64 APK, AAB, Play Store zip, commit `46d7e4c`):
  `https://github.com/Navaneeth006/csn-final-app/releases/tag/android-8`.
- Latest uploaded iOS unsigned release: `ios-2` (unsigned `.ipa`, checksum,
  install steps):
  `https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-2`.
- Builds for commit `46d7e4c` (HTTPS call to the functions; fixes the iOS build):
  Android run `51793314161` passed and published `android-8`. The iOS compile
  check passed. The iOS unsigned run `51793324309` is queued; when it passes a
  new `ios-*` release is published. Update the iOS link above to that tag. See
  `TODO_NEXT.md`.
- An iPhone needs re-signing of the unsigned `.ipa` with a free Apple ID
  (Sideloadly or AltStore); see `IOS_INSTALL_STEPS.txt` in the release. A signed
  iOS `.ipa` for TestFlight or the App Store needs the paid Apple Developer
  Program and the four iOS repository secrets.
- No physical-device test has been run yet. No store upload has happened.

## Builds

GitHub Actions builds a signed Android APK, AAB and Play Store zip from
`csn_live/firebase_defines.json`. The iOS unsigned IPA workflow builds the full
iOS app without signing and publishes it to GitHub Releases. The iOS compile
check runs without signing.
Local build artifacts and private handoff files stay in `dist/` (ignored by git).

Never commit a service-account JSON file, a keystore, `key.properties`, or
passwords. The staff seed passwords stay in the ignored file
`csn_live/scripts/seed-accounts.local.json`.
