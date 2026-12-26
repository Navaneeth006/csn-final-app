# Run CSN.Live on a Mac and on an iPhone

You need a Mac for the iOS app. Windows cannot build it. Use this guide on your friend's Mac.

The finished app is not a file that you copy to the phone. You build it on the Mac and the Mac installs it on the phone.

> **Latest code (26 Dec 2026):** the scanner crash is fixed (`mobile_scanner` 7.5.1). If you already cloned the repo on the Mac, run `git pull` in the project folder, then run `flutter pub get` and `cd ios && pod install` again. Do this after every `git pull` that changes `pubspec.yaml` or `lib/`.

---

## Part 1 — Get the code on the Mac

Use one of these two ways.

### Way A — GitHub (best, because you need it for the iOS build later)

The code goes to `https://github.com/Navaneeth006/csn-final-app.git`.

On the Windows PC, in the project folder that holds `csn_live/`:

```bash
git init
git add .
git commit -m "CSN.Live app with Firebase"
git branch -M main
git remote add origin https://github.com/Navaneeth006/csn-final-app.git
git push -u origin main
```

Log in to GitHub when Git asks. The `.gitignore` keeps the APK and zip files out of the push.

On the Mac, in Terminal:

```bash
git clone https://github.com/Navaneeth006/csn-final-app.git
cd csn-final-app
```

### Way B — Copy the zip file

1. On the Windows PC, take `dist/csn_live_ios_project.zip` (675 KB).
2. Send it to the Mac with AirDrop, iCloud Drive, Google Drive, or email. `dist/csn_live_ios_project.zip` also works.
3. On the Mac, double-click the zip. You get a folder named `csn_live`.

Keep `firebase_defines.json` inside the `csn_live` folder. Firebase sign-in needs it.

---

## Part 2 — Install the tools on the Mac

Do these one time.

1. **Xcode** — open the App Store, search `Xcode`, install it (about 12 GB, plus 20 GB more while it sets up). Then open Terminal and run:

   ```bash
   sudo xcodebuild -license accept
   xcode-select --install
   ```

2. **Flutter** — the app is a Flutter project:

   ```bash
   brew install --cask flutter
   ```

   If `brew` is missing, install Homebrew first from <https://brew.sh>, then run the line above.

3. **CocoaPods** — the iOS libraries need it:

   ```bash
   brew install cocoapods
   ```

4. **Check everything**:

   ```bash
   flutter doctor
   ```

   Fix the red crosses. The line for `Xcode` must be green. `CocoaPods` must be green. You do not need to fix the Android lines on the Mac.

   The project needs Flutter 3.44.2 or newer, and Xcode 16 or newer.

---

## Part 3 — Run the app on the iPhone

1. Connect the iPhone to the Mac with a cable. Tap **Trust** on the phone and enter the phone passcode.

2. Open Terminal in the project folder:

   ```bash
   cd csn-final-app/csn_live
   flutter pub get
   cd ios && pod install && cd ..
   ```

   `pod install` takes 5 to 15 minutes the first time. It downloads the video library (MobileVLCKit).

3. Set the signing team one time. Open the Xcode project:

   ```bash
   open ios/Runner.xcworkspace
   ```

   In Xcode:
   - Click **Runner** in the left list.
   - Open the **Signing & Capabilities** tab.
   - Tick **Automatically manage signing**.
   - In **Team**, choose the Apple ID of your friend. Add it with **Add an Account** if the list is empty.
   - Keep the Bundle Identifier as `com.csnlive.app`. If Xcode says it is taken, use `com.csnlive.app.test` and tell me, because Firebase must be told the new name.
   - Close Xcode.

4. Run the app from Terminal, not from the Xcode Run button:

   ```bash
   flutter run --dart-define-from-file=firebase_defines.json
   ```

   Pick the iPhone when Flutter asks. The first install takes 3 to 8 minutes.

   Use this Terminal command every time. The Xcode Run button skips `firebase_defines.json`, so the app starts without Firebase and the default logins fail. The Terminal also shows the error messages. If the app stops, copy the last 30 lines.

   The iPhone simulator has no camera. To test the QR scanner, run on a real iPhone.

5. First launch on the phone: open **Settings → General → VPN & Device Management**, tap your friend's Apple ID, and tap **Trust**.

6. In the app, open the person icon, then **Admin / Club sign in**:

   | Role | Email |
   | --- | --- |
   | Admin | `admin@csnlive.app` |
   | Red Table club | `redtable@csnlive.app` |
   | City Cues club | `citycues@csnlive.app` |

   The passwords are in the private handoff file (`owner-handoff-accounts.txt`).
   They are not in this repo.

   If the sign-in fails, the Firebase values did not reach the build. Run step 4 again from the `csn_live` folder.

---

## Part 4 — What a free Apple ID can do

A free Apple ID is enough to test on the phone. It has limits:

- The app stops working after **7 days**. Run `flutter run` again to install it again.
- Only **3 apps** from a free account at one time.
- No push notifications.
- After 7 days, install it again from the Mac.

For a test longer than 7 days, or for TestFlight, you need the Apple Developer Program (99 USD a year).

---

## Part 5 — Optional: TestFlight for other people

TestFlight lets other people test without a cable. It needs the paid Apple Developer Program.

1. Join the program at <https://developer.apple.com/programs/> with the owner's Apple ID.
2. Create the app in <https://appstoreconnect.apple.com> with bundle ID `com.csnlive.app`.
3. In Xcode, set the team, then run:

   ```bash
   flutter build ipa --release --dart-define-from-file=firebase_defines.json
   ```

4. Upload the `.ipa` with **Transporter** (free in the App Store) to App Store Connect.
5. Add testers in App Store Connect → **TestFlight**.

You can also build the `.ipa` on GitHub, without a Mac. Push the code to GitHub (Part 1, Way A), then add the four secrets in `.github/workflows/ios-ipa.yml` and run the workflow. `docs/IOS_BUILD_HANDOFF.md` gives the exact Apple clicks for the certificate, the profile and the secrets.

---

## Problems you may see

| Message | Fix |
| --- | --- |
| `CocoaPods not installed` | `brew install cocoapods`, then run `pod install` again in `ios/`. |
| `No signing certificate` | Choose a Team in Xcode, Signing & Capabilities. |
| `Unable to install … device not paired` | Tap **Trust** on the phone, then unplug and plug the cable. |
| `Runner requires a development team` | Do Part 3, step 3 again. |
| `The app is damaged` | The build did not sign. Check the Team, then run `flutter clean` and step 4. |
| Sign-in fails in the app | You used the Xcode Run button. Use `flutter run --dart-define-from-file=firebase_defines.json`. |
| QR scan or camera does nothing | Say **Allow** for the camera. If you tapped Deny, open the phone Settings → CSN.Live → Camera. |

A video recording test needs a real camera on the same Wi-Fi network. The Mac simulator has no camera, so test on the phone.
