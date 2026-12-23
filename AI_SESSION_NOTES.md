# CSN.Live — session notes

Updated: 23 Dec 2026

## Done

- Flutter app for Android + iOS with Firebase Auth, Firestore and Storage.
- Test leftovers removed: no password card in the app, no debug demo sign-in, no
  sample data seeding. Staff accounts are real Firebase users with role claims.
- Firebase helper scripts read the project ID and API key from one file:
  `csn_live/firebase_defines.json`. No old project ID is in the source.
- Android upload key made (kept outside git in `dist/android-upload-key/`) and its
  four values added as GitHub repository secrets.
- GitHub workflows: Android signed build (APK + AAB + `android-play-upload.zip`),
  iOS unsigned compile check (also packs `ios-store-upload.zip`), iOS signed IPA.
- New public repo: `https://github.com/Navaneeth006/csn-final-app`.

## Waiting

- Owner's new Firebase project (Cue Sports account) and Blaze billing
  (24 Dec 2026). Then fill `firebase_defines.json`, run the scripts, deploy rules,
  and publish the release.
- Paid Apple Developer Program for a signed `.ipa`.
- Real phone tests (`csn_live/docs/DEVICE_TEST_PLAN.md`).

## Rules

- Never commit keys, keystores, `key.properties`, service-account JSON, profiles or
  passwords. `dist/` and `seed-accounts.local.json` are ignored.
- Do not touch the website Firebase project (`csnliveweb`).
- Do not publish an APK/AAB built with empty Firebase values.
