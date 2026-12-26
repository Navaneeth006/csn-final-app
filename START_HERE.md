# CSN.Live — start here

For direct APK/IPA downloads or to start a fresh build, open
[`DOWNLOAD_BUILDS.md`](DOWNLOAD_BUILDS.md).

| File | What it gives you |
| --- | --- |
| `TODO_NEXT.md` | What is left to do, in order. Start here tomorrow. |
| `csn_live/FIREBASE_SETUP.md` | Owner project `csn-live-app-32bf0`: what is done, Storage notes, scripts. |
| `csn_live/docs/PLAY_UPLOAD_STEPS.md` | What is in the Play Store zip and how to upload it. |
| `csn_live/docs/STORE_RELEASE_CHECKLIST.md` | Play and App Store tasks, limits and facts. |
| `csn_live/docs/RUN_ON_MAC.md` | How to run the app on an iPhone. |
| `csn_live/docs/IOS_BUILD_HANDOFF.md` | Apple certificate, profile and the four iOS GitHub secrets. |

## Current state

- Backend: owner project `csn-live-app-32bf0` (account
  `cuesportsnetworklive@gmail.com`). Blaze is on. Auth, Firestore, Cloud Storage,
  rules, staff accounts and starter data are live. Image uploads were tested.
  Only Email/Password sign-in is on; Google sign-in is off.
- Admin panel: **Add club** creates the club and its login in one step. Edit a
  club to set a new password. **Forgot password?** sends a reset link.
- Cloud Functions `setClubLogin` and `deleteClubLogin` are live. Admin can add
  a club and its login in one step, and reset a club password.
- Android signing key, GitHub Actions and store packaging are ready. Latest
  signed release: `android-11` (event save fix, commit `33a6614`):
  `https://github.com/Navaneeth006/csn-final-app/releases/tag/android-11`.
- Latest uploaded iOS unsigned build: `ios-8` (event save fix, commit
  `33a6614`):
  `https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-8`. To install
  it on an iPhone, sign it with a free Apple ID through Sideloadly or AltStore
  (`IOS_INSTALL_STEPS.txt` in the release).
- Club delete crash and scanner crash are fixed. `mobile_scanner` is 7.5.1.
  The scan page stops the camera before it closes and shows a **Try again**
  panel if the camera cannot open. A wrong QR keeps the page open and shows
  help: same Wi-Fi, try again, contact CSN.Live support. The app writes an
  error log on the phone; **Send app log** shares it.
- To run the app on a MacBook and an iPhone, follow
  `csn_live/docs/RUN_ON_MAC.md`. Run `git pull`, `flutter pub get` and
  `cd ios && pod install` before `flutter run`.
- No signed iOS `.ipa` for TestFlight or the App Store yet: it needs the paid
  Apple Developer Program and the four iOS secrets (`ios-ipa.yml`).
- The app has not been tested on a real phone yet. See
  `csn_live/docs/DEVICE_TEST_PLAN.md`.

## Repo and logins

- Repo: `https://github.com/Navaneeth006/csn-final-app`
- Staff emails: `admin@csnlive.app`, `redtable@csnlive.app`,
  `citycues@csnlive.app`. Passwords are in the private handoff file
  (`owner-handoff-accounts.txt`), not in this repo. The app does not show them.
