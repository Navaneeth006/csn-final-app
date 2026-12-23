# CSN.Live

Flutter app for Android and iOS: public club and event pages, staff sign-in,
camera QR scan, RTSP/RTSPS/RTMP/RTMPS/HLS live view, and recording of the camera
stream with an OBS overlay and the CSN.Live logo.

## Backend

Owner Firebase project: **`csn-live-app-32bf0`** (display name `csn-live-app`),
owner account `cuesportsnetworklive@gmail.com`. Auth (Email/Password), Firestore
(in `asia-south1`), rules, staff accounts, clubs and events are live. Cloud
Storage waits for Blaze billing. See `csn_live/FIREBASE_SETUP.md`.

## Folders

| Path | What it is |
| --- | --- |
| `csn_live/` | Flutter app: `lib/`, `android/`, `ios/`, rules, scripts, docs |
| `csn_live/FIREBASE_SETUP.md` | Project values, setup steps, helper scripts |
| `csn_live/docs/` | Store checklist, Play upload steps, Mac/iPhone guide, iOS signing, test plan |
| `.github/workflows/` | Android signed build, iOS signed IPA, iOS build check |

## Current state (23 Dec 2026)

- Owner backend is set up except Cloud Storage (needs Blaze billing).
- Android upload key and GitHub Actions are ready.
- No physical-device test has been run yet. No store upload has happened.
- A signed iOS `.ipa` needs the paid Apple Developer Program and the four iOS
  repository secrets.

## Builds

GitHub Actions builds a signed Android APK, AAB and Play Store zip from
`csn_live/firebase_defines.json`. The iOS compile check runs without signing.
Local build artifacts and private handoff files stay in `dist/` (ignored by git).
