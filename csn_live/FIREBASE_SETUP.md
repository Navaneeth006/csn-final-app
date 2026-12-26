# CSN.Live Firebase backend

The app uses Firebase Authentication (Email/Password), Cloud Firestore and Cloud
Storage. The backend is the owner's project **`csn-live-app-32bf0`** (display name
`csn-live-app`) in the owner's Google account. The website project `csnliveweb` is
not used.

## Current status (23 Dec 2026)

Done in `csn-live-app-32bf0` (Blaze plan is on):

- Android app `com.csnlive.app` (CSN.Live Android) and iOS app `com.csnlive.app`
  (CSN.Live iOS) are registered. The upload key SHA-1 and SHA-256 are added to the
  Android app.
- Cloud Firestore `(default)` database is in `asia-south1`. Firestore rules are
  deployed from `firebase/firestore.rules`.
- Email/Password sign-in is on. It was enabled with
  `firebase deploy --only auth` (see `firebase.json`).
- Cloud Storage default bucket `csn-live-app-32bf0.firebasestorage.app` is in
  `asia-south1`. Storage rules are deployed from `firebase/storage.rules`.
  Upload of a club logo with the Club account and public read were tested. Writes
  to another club and non-image writes were rejected.
- Three staff accounts with role claims, two clubs and three events exist.
  Sign-in and claims for all three accounts are verified.
- `firebase_defines.json` and `.firebaserc` point to this project.
- The Firestore, Storage and Identity Toolkit APIs are enabled.

Still waiting:

- The paid Apple Developer Program for a signed iOS `.ipa`.

## Storage

Storage is set up. No app rebuild is needed: the bucket name is already in
`firebase_defines.json`. To re-deploy the Storage rules after a change, run from
`csn_live/`:

```bash
firebase deploy --only storage --project csn-live-app-32bf0
```

Storage rules allow public reads of `club-assets/{clubId}/...`. Writes need an
Admin or the matching Club account and accept JPEG, PNG or WebP files under
10 MB. Set a budget alert in Google Cloud Billing and check the Firebase Usage
page.

## Publish an Android release

GitHub **Actions > Android signed build > Run workflow**, tick **create_release**.
The workflow builds the signed APK, AAB and `android-play-upload.zip` and attaches
them to a GitHub Release. The current release is `android-8` (commit
`46d7e4c`):
`https://github.com/Navaneeth006/csn-final-app/releases/tag/android-8`.
See `docs/PLAY_UPLOAD_STEPS.md`.

## Publish an iOS build (unsigned)

GitHub **Actions > iOS unsigned IPA > Run workflow**, tick **create_release**.
The macOS runner builds the full iOS app with `firebase_defines.json` and no
signing, packs `csn-live-unsigned.ipa`, and attaches it to a GitHub Release with
`SHA256SUMS.txt` and `IOS_INSTALL_STEPS.txt`. The current release is `ios-5`:
`https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-5`.
The iOS unsigned run `51793324309` for commit `46d7e4c` is queued; when it
passes, a newer `ios-*` tag appears on the Releases page.

The `.ipa` is not signed by Apple, so an iPhone cannot install it straight from
Files. Sign it with a free Apple ID on Windows or Mac with Sideloadly or AltStore
(7 days per signing). TestFlight and the App Store need the paid Apple Developer
Program and the **iOS signed IPA** workflow with the four iOS secrets.

## Club logins from the admin panel

The admin can create a club and its login in one step. In the app, sign in as
the admin, tap **Add club**, fill the club details, the **Club login email**
and the **Club login password**, then tap **Save**. The app saves the club and
calls the `setClubLogin` Cloud Function over HTTPS with the admin ID token (no
`cloud_functions` plugin, so the iOS build stays clean). The function creates the Firebase Auth
user with the `clubId` claim, or sets a new password if that email already has
this club's login. A box then shows the email and password with a **Copy**
button. The password is not saved in the app.

To reset a club password, edit the club, type a new password in **New login
password (optional)** and tap **Save**. The admin can also use **Forgot
password?** on the sign-in screen. That sends a reset link to the email. It
needs a real inbox, like Gmail; the `@csnlive.app` seed emails have no inbox.

When the admin deletes a club, the app also calls `deleteClubLogin` to remove
its login.

The two callables live in `functions/` (project `csn-live-app-32bf0`,
region `us-central1`, runtime Node.js 22). Only an account with the `admin`
claim can call them; a club account gets `permission-denied`.

```bash
cd csn_live/functions
npm install
cd ..
firebase deploy --only functions --project csn-live-app-32bf0 --force
```

Firebase Auth has only **Email/Password** on. Google sign-in is off; the app
code does not use it.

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
  Storage rules.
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

Only Email/Password sign-in is enabled in Firebase Auth; Google sign-in is off
and the app code does not use it. The GitHub Android workflow reads the upload
key from repository secrets.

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
