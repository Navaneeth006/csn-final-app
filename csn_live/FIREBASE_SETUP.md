# CSN.Live Firebase backend

The app uses Firebase Authentication (Email/Password), Cloud Firestore and Cloud
Storage. The backend is the owner's project **`csn-live-app-32bf0`** (display name
`csn-live-app`) in the owner's Google account. The website project `csnliveweb` is
not used.

## Current status (23 Dec 2026)

Done in `csn-live-app-32bf0`:

- Android app `com.csnlive.app` (CSN.Live Android) and iOS app `com.csnlive.app`
  (CSN.Live iOS) are registered. The upload key SHA-1 and SHA-256 are added to the
  Android app.
- Cloud Firestore `(default)` database is created in `asia-south1`. Firestore
  rules are deployed from `firebase/firestore.rules`.
- Email/Password sign-in is on. It was enabled with
  `firebase deploy --only auth` (see `firebase.json`).
- Three staff accounts with role claims, two clubs and three events exist.
  Sign-in and claims for all three accounts are verified.
- `firebase_defines.json` and `.firebaserc` point to this project.
- The Firestore, Storage and Identity Toolkit APIs are enabled.

Still waiting:

- **Blaze billing on this project.** Cloud Storage for Firebase is not set up yet.
  Club logo and event poster uploads fail until it is set up. The rest of the app
  works.
- The paid Apple Developer Program for a signed iOS `.ipa`.

## Turn on Blaze and Storage (after 24 Dec 2026)

1. In the owner account, open the project `csn-live-app-32bf0` and click
   **Upgrade** to Blaze. Pick the owner's billing account.
2. Open **Build > Storage > Get Started**. Choose a location close to the clubs,
   for example `asia-south1`, and finish. This creates the default bucket
   `csn-live-app-32bf0.firebasestorage.app`.
3. From `csn_live/`, deploy the Storage rules:

   ```bash
   firebase deploy --only storage --project csn-live-app-32bf0
   ```

4. Run `node scripts/enable-apis.cjs` if the Storage download URL or any API is
   missing. No app rebuild is needed for Storage: the bucket name is already in
   `firebase_defines.json`.
5. Publish the Android release: GitHub **Actions > Android signed build > Run
   workflow**, tick **create_release**.

## Project values

`firebase_defines.json` is the project file the app build and the helper scripts
use. `.firebaserc` sets the default project for the Firebase CLI.

| Key in `firebase_defines.json` | Meaning |
| --- | --- |
| `CSN_FB_PROJECT_ID` | `csn-live-app-32bf0` |
| `CSN_FB_API_KEY` | Android app API key |
| `CSN_FB_IOS_API_KEY` | iOS app API key |
| `CSN_FB_WEB_API_KEY` | Web API key, used by the helper scripts |
| `CSN_FB_SENDER_ID` | Firebase project number (888824662252) |
| `CSN_FB_STORAGE_BUCKET` | `csn-live-app-32bf0.firebasestorage.app` |
| `CSN_FB_ANDROID_APP_ID` | Android app ID |
| `CSN_FB_IOS_APP_ID` | iOS app ID |

These client values are not service-account secrets. Never commit a
service-account JSON file, a keystore, `key.properties` or passwords.

## Firebase CLI login

On this PC, the Firebase CLI is signed in as the owner Google account. If it signs
out, run `firebase login` and use the owner account.

## Helper scripts

`scripts/enable-apis.cjs`, `scripts/auth-status.cjs`, `scripts/billing-status.cjs`
and `scripts/provision-defaults.cjs` use the Firebase CLI login on this PC. They
read the project ID and API key from `firebase_defines.json`; no key file is
written.

- `node scripts/enable-apis.cjs` — enable the APIs and Email/Password sign-in.
- `firebase deploy --only auth --project csn-live-app-32bf0` — deploy the Auth
  providers from `firebase.json` (works on Spark).
- `node scripts/initialize-auth.cjs` — Identity Platform initialisation; it needs
  Blaze. Use the `firebase deploy --only auth` command instead.
- `firebase deploy --only firestore:rules --project csn-live-app-32bf0` — deploy
  the Firestore rules.
- `firebase deploy --only storage --project csn-live-app-32bf0` — deploy the
  Storage rules after Storage is set up.
- `node scripts/provision-defaults.cjs` — create the staff users with role claims
  and the starter clubs and events. It reads the ignored file
  `scripts/seed-accounts.local.json` (not in git). The app does not show
  passwords.

`scripts/set-user-role.cjs` assigns a role to a user with the Firebase Admin SDK
and Application Default Credentials. Do not store that credential in this folder.

```powershell
$env:FIREBASE_PROJECT_ID = "csn-live-app-32bf0"
$env:GOOGLE_APPLICATION_CREDENTIALS = "C:\private\firebase-admin-service-account.json"
npm --prefix scripts install
node scripts/set-user-role.cjs admin@example.com admin
node scripts/set-user-role.cjs club@example.com club club-document-id
```

The Admin user gets the `admin` claim. A Club user gets the `clubId` claim. The
club ID must match a document in Firestore's `clubs` collection. Ask each user to
sign out and in again after a claim change.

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

## Data layout

- `clubs/{clubId}`: public club details and logo download URL.
- `events/{eventId}`: event details, club ID, scheduled start/end, status mode,
  thumbnail URL and YouTube link.
- `club-assets/{clubId}/...`: uploaded club logo and event poster images.
- Firebase Authentication custom claims: platform Admin or a single Club ID.
- Camera stream links, OBS overlay URLs, generated camera QR codes and recorded
  videos are not uploaded to Firebase. QRs contain camera connection details, and
  recordings stay on the phone.

Event cards subscribe to Firestore updates. Scheduled events derive
Upcoming/Live/Completed from their start and end times on every device. A Club or
Admin can turn off automatic timing and set the status manually.
