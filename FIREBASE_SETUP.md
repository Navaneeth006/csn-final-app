# CSN.Live Firebase backend

The app uses Firebase Authentication (Email/Password), Cloud Firestore and Cloud
Storage. The backend is the owner's project **`csn-live-app-32bf0`** (display name
`csn-live-app`) in the owner's Google account. The website project `csnliveweb` is
not used.

See `csn_live/FIREBASE_SETUP.md` for the full setup and helper scripts. This file
is the short version.

## Current status (23 Dec 2026)

Live in `csn-live-app-32bf0` (Blaze plan is on):

- Email/Password sign-in (Auth) is on. It was enabled with
  `firebase deploy --only auth` (see `csn_live/firebase.json`).
- Cloud Firestore `(default)` database is in `asia-south1`. Firestore rules are
  deployed from `csn_live/firebase/firestore.rules`.
- Cloud Storage default bucket `csn-live-app-32bf0.firebasestorage.app` is in
  `asia-south1`. Storage rules are deployed from
  `csn_live/firebase/storage.rules`. Upload and public read were tested.
- Three staff accounts with role claims, two clubs and three events exist.
  Sign-in and claims for all three accounts are verified.
- `csn_live/firebase_defines.json` and `csn_live/.firebaserc` point to this
  project.
- Firestore, Storage and Identity Toolkit APIs are enabled.

Pending:

- The paid Apple Developer Program for a signed iOS `.ipa`.

## Storage (done)

The bucket and rules already exist. No app rebuild is needed for Storage: the
bucket name is in `csn_live/firebase_defines.json`. To re-deploy the Storage rules
after a change, run from `csn_live/`:

```bash
firebase deploy --only storage --project csn-live-app-32bf0
```

Storage rules allow public reads of `club-assets/{clubId}/...`. Writes need an
Admin or the matching Club account and accept JPEG, PNG or WebP files under
10 MB. Set a budget alert in Google Cloud Billing and check the Firebase Usage
page.

## Project values

| Key in `csn_live/firebase_defines.json` | Value |
| --- | --- |
| `CSN_FB_PROJECT_ID` | `csn-live-app-32bf0` |
| `CSN_FB_API_KEY` | Android app API key |
| `CSN_FB_IOS_API_KEY` | iOS app API key |
| `CSN_FB_WEB_API_KEY` | Web API key, used by the helper scripts |
| `CSN_FB_SENDER_ID` | `888824662252` |
| `CSN_FB_STORAGE_BUCKET` | `csn-live-app-32bf0.firebasestorage.app` |
| `CSN_FB_ANDROID_APP_ID` | Android app ID |
| `CSN_FB_IOS_APP_ID` | iOS app ID |

These client values are not service-account secrets. Never commit a
service-account JSON file, a keystore, `key.properties` or passwords.

## Firebase CLI login

On this PC, the Firebase CLI is signed in as the owner Google account. If it signs
out, run `firebase login` and use the owner account.

## Helper scripts

`csn_live/scripts/` holds the helpers. They use the Firebase CLI login on this PC
and read the project ID and API key from `firebase_defines.json`; no key file is
written.

- `node scripts/enable-apis.cjs` — enable the APIs.
- `firebase deploy --only auth --project csn-live-app-32bf0` — deploy the Auth
  providers from `firebase.json` (works on Spark).
- `node scripts/initialize-auth.cjs` — Identity Platform initialisation; it needs
  Blaze. Use the `firebase deploy --only auth` command instead.
- `firebase deploy --only firestore:rules --project csn-live-app-32bf0` — deploy
  the Firestore rules.
- `firebase deploy --only storage --project csn-live-app-32bf0` — deploy the
  Storage rules.
- `node scripts/auth-status.cjs` — show the Auth provider status.
- `node scripts/billing-status.cjs` — show the billing status.
- `node scripts/provision-defaults.cjs` — create the staff users with role claims
  and the starter clubs and events. It reads the ignored file
  `scripts/seed-accounts.local.json` (not in git). The app does not show
  passwords.
- `node scripts/set-user-role.cjs` — assign an Admin or Club role with the
  Firebase Admin SDK and Application Default Credentials. Do not store that
  credential in this folder.

## Build commands

```bash
cd csn_live
flutter pub get
flutter build apk --release --dart-define-from-file=firebase_defines.json
flutter build appbundle --release --dart-define-from-file=firebase_defines.json
```

On a Mac for iOS:

```bash
flutter build ipa --release --dart-define-from-file=firebase_defines.json
```

Google sign-in is not used by the app code. The GitHub Android workflow reads the
upload key from repository secrets.
