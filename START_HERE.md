# CSN.Live — start here

| File | What it gives you |
| --- | --- |
| `csn_live/FIREBASE_SETUP.md` | Owner project `csn-live-app-32bf0`: what is done, Storage notes, scripts. |
| `csn_live/docs/PLAY_UPLOAD_STEPS.md` | What is in the Play Store zip and how to upload it. |
| `csn_live/docs/STORE_RELEASE_CHECKLIST.md` | Play and App Store tasks, limits and facts. |
| `csn_live/docs/RUN_ON_MAC.md` | How to run the app on an iPhone. |
| `csn_live/docs/IOS_BUILD_HANDOFF.md` | Apple certificate, profile and the four iOS GitHub secrets. |

## Current state

- Backend: owner project `csn-live-app-32bf0` (account
  `cuesportsnetworklive@gmail.com`). Blaze is on. Auth, Firestore, Cloud Storage,
  rules, staff accounts and starter data are live. Image uploads were tested.
- Android signing key, GitHub Actions and store packaging are ready. The first
  signed release is on GitHub Releases (`android-6`):
  `https://github.com/Navaneeth006/csn-final-app/releases/tag/android-6`.
- The iOS build is on GitHub Releases as an unsigned `.ipa` (`ios-2`):
  `https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-2`. It has all
  app features. To install it on an iPhone, sign it with a free Apple ID through
  Sideloadly or AltStore. The steps are in `IOS_INSTALL_STEPS.txt` in the release.
- No signed iOS `.ipa` for TestFlight or the App Store yet: it needs the paid
  Apple Developer Program and the four iOS secrets (`ios-ipa.yml`).
- The app has not been tested on a real phone yet. See
  `csn_live/docs/DEVICE_TEST_PLAN.md`.

## Repo and logins

- Repo: `https://github.com/Navaneeth006/csn-final-app`
- Staff emails: `admin@csnlive.app`, `redtable@csnlive.app`,
  `citycues@csnlive.app`. Passwords are in the private handoff file
  (`owner-handoff-accounts.txt`), not in this repo. The app does not show them.
