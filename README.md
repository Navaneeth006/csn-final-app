# CSN.Live

Flutter app for Android and iOS: public club and event pages, staff sign-in,
camera QR scan, RTSP/RTSPS/RTMP/RTMPS/HLS live view, and recording of the camera
stream with an OBS overlay and the CSN.Live logo.

## Folders

| Path | What it is |
| --- | --- |
| `csn_live/` | Flutter app: `lib/`, `android/`, `ios/`, rules, scripts, docs |
| `csn_live/FIREBASE_SETUP.md` | Firebase project setup and helper scripts |
| `csn_live/docs/` | Store checklist, Play upload steps, Mac/iPhone guide, iOS signing, test plan |
| `.github/workflows/` | Android signed build, iOS signed IPA, iOS build check |

## Current state (23 Dec 2026)

- The app code, Android upload key and GitHub Actions are ready.
- The owner's new Firebase project is not created yet (billing changes on
  24 Dec 2026). `csn_live/firebase_defines.json` is empty until then. A store
  build with empty values compiles but cannot sign in. Do not publish it.
- No physical-device test has been run yet. No store upload has happened.
- A signed iOS `.ipa` needs the paid Apple Developer Program and the four iOS
  repository secrets.

## Builds

GitHub Actions builds a signed Android APK and AAB (with the Play Store zip) when
`firebase_defines.json` is filled. The iOS compile check runs without signing.
Local build artifacts and private handoff files stay in `dist/` (ignored by git).
