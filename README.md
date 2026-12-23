# CSN.Live

Flutter app for Android and iOS: public club and event pages, staff sign-in,
camera QR scan, RTSP/RTSPS/RTMP/RTMPS/HLS live view, and recording of the camera
stream with an OBS overlay and the CSN.Live logo.

## Backend

Owner Firebase project: **`csn-live-app-32bf0`** (display name `csn-live-app`),
owner account `cuesportsnetworklive@gmail.com`.

| Part | State |
| --- | --- |
| Auth (Email/Password) | **Live.** Turned on with `firebase deploy --only auth`. Three staff accounts with role claims work. |
| Firestore (`asia-south1`) | **Live.** Rules deployed. Two clubs and three events exist. |
| Cloud Storage | **Pending.** Needs Blaze billing on this project (billing change on 24 Dec 2026). Storage rules are ready in `csn_live/firebase/storage.rules` but not deployed. Logo and poster uploads fail until Storage is set up. |

See `csn_live/FIREBASE_SETUP.md` for the full setup and the Blaze/Storage steps.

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
| `.github/workflows/` | Android signed build, iOS signed IPA, iOS build check |

## Current state (23 Dec 2026)

- Auth, Firestore, rules, staff accounts and starter data are live on the owner
  project. Cloud Storage waits for Blaze billing.
- Android upload key and GitHub Actions are ready.
- No physical-device test has been run yet. No store upload has happened.
- A signed iOS `.ipa` needs the paid Apple Developer Program and the four iOS
  repository secrets.

## Builds

GitHub Actions builds a signed Android APK, AAB and Play Store zip from
`csn_live/firebase_defines.json`. The iOS compile check runs without signing.
Local build artifacts and private handoff files stay in `dist/` (ignored by git).

Never commit a service-account JSON file, a keystore, `key.properties`, or
passwords. The staff seed passwords stay in the ignored file
`csn_live/scripts/seed-accounts.local.json`.
