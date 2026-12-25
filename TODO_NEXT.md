# CSN.Live — what is left to do

Updated: 25 Dec 2026 (evening). Full details are in `README.md` and
`csn_live/FIREBASE_SETUP.md`.

## Done today (owner project `csn-live-app-32bf0`)

- Cloud Functions `setClubLogin` and `deleteClubLogin` are live in `us-central1`
  (Node.js 22). Only the admin role can call them. Tested on the owner project:
  create a login, `clubId` claim is set, a club account is blocked, password
  reset works, a weak password is rejected, delete removes the login, password
  reset email request is accepted.
- Admin panel: **Add club** saves the club and creates its login in one step.
  Edit a club to set a new login password. Deleting a club also removes its
  login. A box shows the login details with a Copy button.
- Sign-in screen: email format check, password check, **Forgot password?**
  reset link.
- The **Open-source licenses** button is removed from Account access.
- Events with **Auto update event status** on change from Upcoming to Live to
  Completed by their start and end times. The home, events, club and event
  detail screens refresh every 30 seconds.
- Club delete crash fixed (event IDs are copied before the delete loop).
- Google sign-in is OFF. Firebase Auth has only Email/Password on.
- Builds for commit `46d7e4c` on GitHub Actions:
  - Android signed build run `51793314161`: **passed** → release `android-8`.
  - iOS build check run `51793283063`: **passed**.
  - iOS unsigned IPA run `51793324309`: still **queued** when this list was
    written.

## 1. Check the iOS unsigned build (do this first)

1. Open https://github.com/Navaneeth006/csn-final-app/actions and open run
   `51793324309` (iOS unsigned IPA).
2. If it passed, a new `ios-*` release is on the Releases page. Copy its link.
3. Update the iOS release link in `README.md`, `START_HERE.md`,
   `csn_live/FIREBASE_SETUP.md`, `csn_live/docs/IOS_BUILD_HANDOFF.md`,
   `csn_live/docs/STORE_RELEASE_CHECKLIST.md` (they still say `ios-2`).
4. If it failed, open the failed step log and fix it. The earlier iOS failure
   was a plugin SDK conflict; `cloud_functions` was removed and the app now
   calls the functions over HTTPS, so no extra plugin is needed.

## 2. Test on real phones

- Android: install the newest signed APK from Releases. Test:
  - admin sign in;
  - **Add club** with a new login email and password;
  - sign out and sign in as the new club;
  - edit the club event;
  - edit the club and set a new password;
  - **Forgot password?** with a Gmail address;
  - delete the club (its login must stop working);
  - set an event to start in 2 minutes and check it turns Live, then Completed.
- iPhone: sign the newest unsigned `.ipa` with Sideloadly or AltStore and a free
  Apple ID, then run the same tests.
- Plan: `csn_live/docs/DEVICE_TEST_PLAN.md`.

## 3. Passwords and emails

- Seed emails `admin@csnlive.app`, `redtable@csnlive.app`, `citycues@csnlive.app`
  have no inbox. **Forgot password?** works only with a real inbox (for example
  Gmail). For club accounts the admin can set a new password in the admin panel.
  For the admin account use **Forgot password?** with a real inbox, or Firebase
  Console > Authentication.
- Change the three seed passwords before real use and update the private handoff
  file (`dist/owner-handoff-accounts.txt`).

## 4. Store publishing (needs owner accounts)

- Google Play Console ($25): upload the AAB from the newest `android-*` release
  (`android-play-upload.zip`). Add listing text and screenshots, Play Data
  safety, privacy policy URL and support URL. New personal accounts need a
  closed test with 12 testers for 14 days.
- App Store: paid Apple Developer Program ($99/yr). Add Team ID and four iOS
  secrets (`IOS_CERTIFICATE_BASE64`, `IOS_CERTIFICATE_PASSWORD`,
  `IOS_PROVISIONING_PROFILE_BASE64`, `APPLE_TEAM_ID`), run
  `.github/workflows/ios-ipa.yml`, then TestFlight and App Store Connect.
- Host the privacy policy (template:
  `csn_live/docs/PRIVACY_POLICY_TEMPLATE.md`) and add support email and URL.
- Listing draft: `csn_live/docs/STORE_LISTING_DRAFT.md`.

## 5. Optional cleanup

- `dist/README.md` has old test logins; delete or update it (it is ignored by
  git).
- `tools-tmp/` helper scripts are ignored by git; they are safe to keep.
- `firebase functions:artifacts:setpolicy` can add a cleanup policy for old
  function images (small bill saving). Or deploy with
  `firebase deploy --only functions --force`.
