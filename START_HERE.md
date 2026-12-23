# CSN.Live — start here

Read these in this order:

| File | What it gives you |
| --- | --- |
| `csn_live/FIREBASE_SETUP.md` | The new owner Firebase project steps and helper scripts. |
| `csn_live/docs/PLAY_UPLOAD_STEPS.md` | What is in the Play Store zip and how to upload it. |
| `csn_live/docs/STORE_RELEASE_CHECKLIST.md` | Play and App Store tasks, limits and facts. |
| `csn_live/docs/RUN_ON_MAC.md` | How to run the app on an iPhone. |
| `csn_live/docs/IOS_BUILD_HANDOFF.md` | Apple certificate, profile and the four iOS GitHub secrets. |

## Current state

- The owner's new Firebase project is waiting for the owner (billing changes on
  24 Dec 2026). Until then `csn_live/firebase_defines.json` is empty and no store
  build can sign in. Do not publish a store build yet.
- Android signing key, GitHub Actions and store packaging are ready.
- No signed iOS `.ipa` yet: it needs the paid Apple Developer Program.
- The app has not been tested on a real phone yet. See
  `csn_live/docs/DEVICE_TEST_PLAN.md`.

## Repo and logins

- Repo: `https://github.com/Navaneeth006/csn-final-app`
- Staff emails: `admin@csnlive.app`, `redtable@csnlive.app`,
  `citycues@csnlive.app`. Passwords are in the private handoff file
  (`owner-handoff-accounts.txt`), not in this repo. The app does not show them.
