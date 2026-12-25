# CSN.Live — session notes

Updated: 23 Dec 2026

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
- Release `android-5` published 25 Dec 2026 with the signed arm64 APK, AAB,
  Play Store zip and SHA256SUMS.txt.
- Release `ios-1` published 25 Dec 2026 with the unsigned iOS `.ipa`,
  SHA256SUMS.txt and IOS_INSTALL_STEPS.txt.
- Repo: `https://github.com/Navaneeth006/csn-final-app`.

## Rules

- Never commit keys, keystores, `key.properties`, service-account JSON, profiles or
  passwords. `dist/` and `seed-accounts.local.json` are ignored.
- Do not touch the website project `csnliveweb`.
- Do not publish an APK/AAB built with empty Firebase values.
