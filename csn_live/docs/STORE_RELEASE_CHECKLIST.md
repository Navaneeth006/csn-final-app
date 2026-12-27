# Store release checklist

This is a working checklist, not a claim that the stores have approved the app. Store requirements change; check the linked official pages again on submission day.

## Staff logins

`node scripts/provision-defaults.cjs` creates the three staff accounts (real Firebase Auth users with role claims) in the owner's new Firebase project. It reads the ignored local file `scripts/seed-accounts.local.json`. The app does **not** show passwords. The passwords are in the private handoff file, not in this repo. Give the reviewer one Admin login in Play Console > App access and in App Store Connect > App Review Information. Never publish the Admin password in the app description.

To add a club login later: the admin does it in the app in one step. Sign in as the admin, tap **Add club**, enter the club details, the **Club login email** and the **Club login password**, then tap **Save**. The app creates the club, the Firebase Auth user and the `clubId` claim through the `setClubLogin` Cloud Function. To reset a club password, edit the club and enter a new password, or use **Forgot password?** on the sign-in screen. The admin can still use `node scripts/set-user-role.cjs` for extra Admin accounts.

## Camera protocols

The player uses LibVLC, so these links work: RTSP, RTSPS, RTMP, RTMPS, and HTTP/HTTPS (HLS `.m3u8`). The QR label and the manual field accept all of them. The record button records the camera stream and the overlay, then saves an MP4 to the phone gallery. It is not a screen capture.

## Google Play

- Connect the production Firebase project and verify Admin/Club roles and rules.
- Cloud Storage is enabled on the Blaze pay-as-you-go plan. Set a Google Cloud
  Billing budget alert and check current regional storage/download rates.
- Create an upload key and keep it in a secure password manager. Put only local values in ignored `android/key.properties`; never include it in the zip.
- Build a signed Android App Bundle (`.aab`) with release signing and production Firebase identifiers. The debug APK is for review only.
- This project targets Android API 36. Google's current schedule requires API 36 for new apps and updates from 31 August 2026; verify the live requirement before uploading.
- Complete the store listing, app access instructions for reviewers, content rating, target audience, Data safety form, privacy policy URL, support contact, and screenshots.
- Disclose RTSP camera connections, account email, user-provided club/event images, external YouTube links, and Firebase storage/authentication accurately in the Data safety form.
- Verify the foreground recording notification and camera recording disclosures on supported physical devices.

## Apple App Store

- On a Mac, run CocoaPods, open the Xcode workspace, select the `com.csnlive.app` bundle ID, add the owner's Apple signing team, and build a signed archive for TestFlight/App Store Connect.
- Test scanner, local-network RTSP playback, camera video recording, overlay frame capture/composition, gallery save, app background behavior, and recording interruption on actual iPhone/iPad hardware. Use `docs/DEVICE_TEST_PLAN.md`.
- Supply App Store Connect privacy details, a public privacy policy, support URL, app description, screenshots, age rating, and reviewer account instructions.
- Accounts are staff-created outside the app; if in-app account creation is introduced, add in-app account deletion before release as required by Apple's review rules.
- Verify the visible recording indicator and that the app explains when camera video is being recorded.

## Product and operational checks

- Confirm the organization owns the CSN.Live name, supplied logo, event images, and all stream/overlay URLs it publishes.
- Review the exact bundled LibVLC/FFmpeg licenses and include the upstream notices/source access required for the chosen binaries; see `THIRD_PARTY_NOTICES.md`.
- Replace sample clubs/events with approved data; keep players, rankings, and scoring out of scope.
- Publish a privacy policy and support contact; define account removal, content moderation, image retention, and Firebase backup procedures.
- Run a final physical-device test matrix across current Android/iOS versions, common screen sizes, camera brands, Wi-Fi conditions, and both overlay/no-overlay recordings.
- Have the account owner review the zipped source, security rules, store listing, privacy text, and release build before uploading.

## Walkthrough: from this folder to a live app

### A. Get the app on a phone today

Android (no store needed):

1. Build a test APK from `csn_live/`: `flutter build apk --release --split-per-abi --target-platform android-arm64 --dart-define-from-file=firebase_defines.json`
2. The file is `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`. Copy it to a phone and tap it. Allow **Install unknown apps** when the phone asks.

iPhone (Windows cannot build or sign iOS files):

- Download the unsigned `.ipa` from the GitHub Release `ios-11`: `https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-11`. Then sign it on Windows or Mac with Sideloadly or AltStore and a free Apple ID. Steps: `IOS_INSTALL_STEPS.txt` in the release.
- A free Apple ID can install on one iPhone for 7 days; TestFlight and the App Store need a paid Apple Developer Program account and the signed workflow in `.github/workflows/ios-ipa.yml`.

### B. Google Play, step by step

1. Make a Google Play Developer account and pay the one-time fee. Use the client's account and card if the client will own the app.
2. Make the upload key once and keep it safe. Losing it blocks all future updates.
   `keytool -genkey -v -keystore csn-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
3. Copy `android/key.properties.example` to `android/key.properties` and fill in the four values. This file stays off source control.
4. Build the bundle: `flutter build appbundle --release --build-name=1.0.0 --build-number=1 --dart-define-from-file=firebase_defines.json`
5. In Play Console: create the app, then complete Store listing, Data safety, Content rating, Target audience, App access (give a test Admin account), and the privacy policy URL.
6. Upload the `.aab` to **Internal testing**, install from the test link, and fix what breaks.
7. New personal developer accounts must run **Closed testing** with 12 testers for 14 days before Production is unlocked. Organization accounts skip this.
8. Roll out to Production. Play reviews the app, usually in a few days. Raise `--build-number` for every upload.

### C. Apple App Store, step by step

**GitHub Actions route (no Mac needed):** the workflow `.github/workflows/ios-ipa.yml` builds and signs the `.ipa` on a macOS runner. It already passes `firebase_defines.json`, so the iOS build gets the Firebase settings. The repository is `https://github.com/Navaneeth006/csn-final-app`. Add four repository secrets: `IOS_CERTIFICATE_BASE64`, `IOS_CERTIFICATE_PASSWORD`, `IOS_PROVISIONING_PROFILE_BASE64`, `APPLE_TEAM_ID` (all from the paid Apple Developer account). Then open Actions > iOS signed IPA > Run workflow. The signed file appears under the run's Artifacts. Exact Apple clicks: `docs/IOS_BUILD_HANDOFF.md`.

The unsigned IPA workflow `.github/workflows/ios-unsigned-release.yml` needs no Apple account. **Actions > iOS unsigned IPA > Run workflow** builds the full app, packs `csn-live-unsigned.ipa`, and publishes it to GitHub Releases with the checksum and install steps. The unsigned compile check `.github/workflows/ios-build-check.yml` runs the same build without the release. Device tests are in `docs/DEVICE_TEST_PLAN.md`.

1. Enroll in the Apple Developer Program (yearly fee). As organization it needs a D-U-N-S number; as individual it needs only an ID.
2. On a Mac: install Xcode, open `ios/Runner.xcworkspace`, set the Runner team to the client's team, and keep bundle ID `com.csnlive.app` (or a new one the client owns).
3. Create the app record in App Store Connect with the same bundle ID, then run `flutter build ipa --release --dart-define-from-file=firebase_defines.json`.
4. Upload the `.ipa` with Transporter or Xcode Organizer.
5. Test through TestFlight on a real iPhone. Check camera QR scan, RTSP playback, recording, overlay and gallery save.
6. Add screenshots, description, privacy answers, age rating, and a reviewer login for the staff screens. Submit for review.
7. Review usually takes one to three days. A rejection lists the rule; fix the named issue and resubmit.

### D. Put the app in the client's name

Do this in the client's accounts, not by copying files:

1. **Firebase:** in the console, Project settings > Users and permissions, add the client as **Owner**. The project keeps its ID, data, users and rules. The app keeps working. This is better than making a second project.
2. **Billing:** the client adds their own card as a new billing account, then Project settings > Usage and billing switches the project to it. Then remove your card.
3. **Google Play:** either create the account in the client's name at the start, or later use Play Console > Setup > Transfer apps. Both accounts must accept.
4. **Apple:** App Store Connect > App > App Information > Transfer App. Both teams must accept, and the app must not have a version waiting for review.
5. **Code and keys:** give the client the source, the upload keystore with its passwords, and access to the GitHub repository. Keep a copy of the keystore yourself; a lost key stops Play updates.
6. **Only if the client wants their own Firebase project:** repeat `FIREBASE_SETUP.md`, write the new values into `firebase_defines.json`, export and import the Firestore data, then build a new `.aab` and `.ipa`. Old installs stay on the old project.

### E. Errors, exceptions and load: what the app does now

What is handled:

- **No network or Firebase down:** public screens still open. Startup reads are wrapped, so a failed read does not crash the app.
- **Bad sign-in:** a short plain-English message shows under the form for a wrong password, a missing account, no internet, or too many tries. An account without a role is told "This account has no CSN.Live Admin or Club access yet."
- **Save or delete failure:** a red message says the change did not save, so the person can try again. A successful save says every phone updates now.
- **Wrong camera or overlay link:** a message lists the links that work (RTSP, RTMP, HLS) or the http/https overlay rule.
- **Recording or FFmpeg failure:** the screen shows "Could not start recording: ..." or "Could not compose the camera and overlay video." The clip is not saved half-made.
- **Recording length:** stops at 60 minutes by design.
- **Image upload:** Storage rules limit a file to 10 MB and to JPEG, PNG or WebP.
- **Release mode:** demo accounts and sample clubs are off.

What is not handled yet, and should be added before launch:

- **No crash reports.** A crash on a client phone leaves no trace. Adding Firebase Crashlytics gives a stack trace per crash. It is a small addition; ask for it.
- **No retry or offline queue.** A write that fails while offline is lost, and the user must try again.
- **No rate limit on sign-in.** Firebase blocks repeated wrong passwords by itself, but a public app can still get sign-up or read abuse. Watch Auth and Firestore usage in the console.

Load facts:

- Firestore free tier: 50k reads, 20k writes and 20k deletes per day. On Blaze you pay per operation after that. Real-time club/event listeners cost one read per changed document per open app.
- Storage: cost is mostly download traffic for logos and posters, not uploads. Keep images small (under 1 MB is enough).
- Camera recording runs on the phone. Firebase never carries the video stream, so adding viewers does not add server load.
- Set a budget alert in Google Cloud Billing and check the Firebase Usage page weekly for the first month.

## Official references

- [Google Play target API requirements](https://support.google.com/googleplay/android-developer/answer/11926878)
- [Google Play Console app setup](https://support.google.com/googleplay/android-developer/answer/9859152)
- [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Apple app privacy details](https://developer.apple.com/app-store/app-privacy-details/)
- [Firebase setup for Flutter](https://firebase.google.com/docs/flutter/setup)
