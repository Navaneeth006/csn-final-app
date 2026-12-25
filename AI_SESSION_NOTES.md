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

## Builds running (evening 25 Dec 2026)

- Commit `46d7e4c` calls the two functions over HTTPS instead of the
  `cloud_functions` plugin (the plugin needed a newer iOS Firebase SDK than
  `firebase_storage` allows, which broke the iOS build).
- Android run `51793314161` passed → release `android-8`. iOS check
  `51793283063` passed. iOS unsigned run `51793324309` was still queued. Latest
  uploaded releases: `android-8`, `ios-2`. Check the iOS run first, then update
  the iOS release links. Task list: `TODO_NEXT.md`.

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
- Release `ios-2` published 25 Dec 2026 with the unsigned iOS `.ipa`,
  SHA256SUMS.txt and IOS_INSTALL_STEPS.txt.
- Repo: `https://github.com/Navaneeth006/csn-final-app`.

## Rules

- Never commit keys, keystores, `key.properties`, service-account JSON, profiles or
  passwords. `dist/` and `seed-accounts.local.json` are ignored.
- Do not touch the website project `csnliveweb`.
- Do not publish an APK/AAB built with empty Firebase values.
