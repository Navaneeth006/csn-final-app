# Connect the CSN.Live Firebase backend

The app uses Firebase Authentication (Email/Password), Cloud Firestore and Cloud
Storage. The backend is the owner's own Firebase project (Cue Sports account).
No other project is used.

## Current status (23 Dec 2026)

- The owner's new Firebase project is not created yet. The owner is busy and the
  billing account changes on 24 Dec 2026.
- `firebase_defines.json` is empty until the project exists. A build with empty
  values compiles but cannot sign in. Do not publish it to a store.
- The Android upload key, GitHub Actions workflows and store packaging are ready.

## One place for the project values

`csn_live/firebase_defines.json` is the only project file to edit. The app build
and all helper scripts read it. `.firebaserc` is local only: copy
`.firebaserc.example` to `.firebaserc` and set the new project ID.

| Key in `firebase_defines.json` | Where to find it |
| --- | --- |
| `CSN_FB_PROJECT_ID` | Project settings > General > Project ID |
| `CSN_FB_API_KEY` | Project settings > General > Web API Key (used by Android) |
| `CSN_FB_IOS_API_KEY` | The same Web API Key, or the iOS app's API key |
| `CSN_FB_SENDER_ID` | Project settings > Cloud Messaging > Sender ID |
| `CSN_FB_STORAGE_BUCKET` | Project settings > General > Storage bucket |
| `CSN_FB_ANDROID_APP_ID` | Project settings > General > Your apps > Android app ID |
| `CSN_FB_IOS_APP_ID` | Project settings > General > Your apps > iOS app ID |

These client values are not service-account secrets. Never commit a
service-account JSON file, a keystore, `key.properties` or passwords.

## Setup on the day the owner project is ready

1. In the **Cue Sports** owner account, create a **new** Firebase project, for
   example `csn-live-prod`. Pick **Blaze** and select the **same billing account**
   as the website project. Do not add any other user to the project. Do not
   change `csnliveweb`; it stays for the website.
2. On this PC, sign the Firebase CLI in with the owner account:
   `firebase logout` then `firebase login`.
3. Register two apps in the new project with package/bundle ID `com.csnlive.app`:
   one Android app and one iOS app.
4. Put all seven values from the table above into `csn_live/firebase_defines.json`.
5. From `csn_live/`, enable the APIs, turn on Email/Password sign-in and deploy the
   rules:

   ```bash
   cp .firebaserc.example .firebaserc      # then put the new project ID in it
   node scripts/enable-apis.cjs
   node scripts/initialize-auth.cjs
   firebase deploy --only firestore:rules,storage --project <new-project-id>
   ```

   **Never leave Firestore in test mode.** The rules in `firebase/firestore.rules`
   allow public reads of clubs and events. Writes need an Admin or Club account.
6. Create the staff logins and starter data. This reads the ignored file
   `scripts/seed-accounts.local.json` and creates three users with role claims,
   two clubs and three events:

   ```bash
   node scripts/provision-defaults.cjs
   ```

   The emails are `admin@csnlive.app`, `redtable@csnlive.app` and
   `citycues@csnlive.app`. The passwords are only in the private handoff file
   and in the ignored local file. The app does not show them.
7. Build and publish: open **Actions > Android signed build > Run workflow** and
   tick **create_release**. The signed APK, AAB and `android-play-upload.zip`
   appear in the run and in the GitHub Release. See `docs/PLAY_UPLOAD_STEPS.md`.

Billing is per project. Cloud Storage for Firebase needs Blaze on a new project.
Set a budget alert in Google Cloud Billing before launch, and check the current
Firebase pricing page.

## Helper scripts

`scripts/enable-apis.cjs`, `scripts/initialize-auth.cjs`, `scripts/auth-status.cjs`,
`scripts/billing-status.cjs` and `scripts/provision-defaults.cjs` use the Firebase
CLI login on this PC. They read the project ID (and API key where needed) from
`firebase_defines.json`; no key file is written.

`scripts/set-user-role.cjs` assigns a role to a user with the Firebase Admin SDK
and Application Default Credentials. Do not store that credential in this folder.

```powershell
$env:FIREBASE_PROJECT_ID = "your-firebase-project-id"
$env:GOOGLE_APPLICATION_CREDENTIALS = "C:\private\firebase-admin-service-account.json"
npm --prefix scripts install
node scripts/set-user-role.cjs admin@example.com admin
node scripts/set-user-role.cjs club@example.com club club-document-id
```

The Admin user gets the `admin` claim. A Club user gets the `clubId` claim. The
club ID must match a document in Firestore's `clubs` collection. Ask each user
to sign out and in again after a claim change.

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

Google sign-in is not used by the app code. Publishing an Android AAB needs the
upload key; the GitHub workflow reads it from repository secrets.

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
