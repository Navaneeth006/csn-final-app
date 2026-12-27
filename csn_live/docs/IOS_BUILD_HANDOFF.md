# What to prepare on the Mac so the iOS app can be built

Read this before you sit at your friend's Mac. It says what to have ready, and what I need from you.

> **No Apple account yet?** The unsigned `.ipa` is on GitHub Releases (`ios-11`):
> `https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-11`. It has all
> app features. Sign it on Windows or Mac with Sideloadly or AltStore and a free
> Apple ID. The steps are in `IOS_INSTALL_STEPS.txt` in the release. Use Route A
> below only when you have the paid Apple Developer Program for TestFlight.

## Two rules first

1. **Do not send me your Apple ID password, the 2FA code, or the `.p12` file in this chat.** I never need them. You type the password and the 2FA code yourself.
2. Secrets go in only two places: GitHub repository secrets, or `Keychain` on the Mac.

## What I can and cannot do

| | Can I do it? |
| --- | --- |
| Build the `.ipa` on GitHub (cloud Mac) after you add 4 secrets | Yes, I can start and watch the workflow only if I have access. You click **Run workflow** and send me the log. |
| Run commands on your friend's Mac | Only if Freebuff runs on that Mac with this project open. |
| Type your Apple ID password or 2FA code | No. Do it yourself. |
| Create the certificate and profile for you | No. Apple requires the account owner. I give the exact clicks below. |

Pick one route. Route A is best for a complete, installable app.

---

## Route A — Build in GitHub Actions (no Mac needed for the build)

This route makes a signed `.ipa` in the cloud. You need the paid **Apple Developer Program** (99 USD a year). A free Apple ID cannot be used here.

### Step 1 — Enroll

1. Open <https://developer.apple.com/programs/enroll/>.
2. Sign in with the Apple ID that will own the app.
3. Pay. Approval can take 24 hours, or more if Apple asks for an ID check.

### Step 2 — Find your Team ID

1. Open <https://developer.apple.com/account>.
2. Click **Membership details**.
3. Copy the **Team ID**. It is 10 letters and numbers, for example `A1B2C3D4E5`.

Send me the Team ID. It is not a secret.

### Step 3 — Create the App ID

1. Open **Certificates, Identifiers & Profiles → Identifiers**.
2. Click **+**, choose **App IDs**, then **App**.
3. Description: `CSN.Live`. Bundle ID: **Explicit** → `com.csnlive.app`.
4. Click **Continue**, then **Register**.

### Step 4 — Create the signing certificate

1. On the Mac, open **Keychain Access → Certificate Assistant → Request a Certificate From a Certificate Authority**.
2. Enter your email, choose **Saved to disk**, click **Continue**, and save `CertificateSigningRequest.certSigningRequest`.
3. In the Apple portal: **Certificates → +** → **Apple Distribution** → upload that file → **Continue** → **Download**.
4. Double-click the downloaded file. It goes into Keychain Access.
5. In Keychain Access, find the new certificate, right-click it, choose **Export**.
6. Save as `distribution.p12`, and type a password. **Write that password down.** This is `IOS_CERTIFICATE_PASSWORD`.

### Step 5 — Create the provisioning profile

1. In the portal: **Profiles → +**.
2. Choose **App Store** for TestFlight and the store. Choose **Ad Hoc** to install straight onto an iPhone; for Ad Hoc you must first add the iPhone's ID in **Devices**, which you get from Xcode or from the iPhone's UDID.
3. Pick the App ID `com.csnlive.app`, then the certificate from Step 4.
4. Name it `CSN Live`, click **Generate**, then **Download**. You get a `.mobileprovision` file.

### Step 6 — Add 4 secrets to GitHub

In Terminal on the Mac, in the folder with the two files:

```bash
base64 -i distribution.p12 | pbcopy
base64 -i CSN_Live.mobileprovision | pbcopy
```

The first line copies the certificate text. The second line copies the profile text. Paste each one into GitHub right away, because the clipboard holds only one at a time.

GitHub → your repo → **Settings → Secrets and variables → Actions → New repository secret**:

| Secret name | Value |
| --- | --- |
| `IOS_CERTIFICATE_BASE64` | the `base64` text of `distribution.p12` |
| `IOS_CERTIFICATE_PASSWORD` | the password you typed in Step 4.6 |
| `IOS_PROVISIONING_PROFILE_BASE64` | the `base64` text of the `.mobileprovision` file |
| `APPLE_TEAM_ID` | the 10-character Team ID from Step 2 |

### Step 7 — Run the build

1. GitHub → **Actions** → **iOS signed IPA** → **Run workflow**.
2. Export method: `app-store` for TestFlight, `ad-hoc` to install straight onto an iPhone.
3. Wait about 15 minutes. A green tick gives you the artifact `csn-live-signed-ipa`.
4. Send me the log if any step goes red. The workflow names the exact problem, for example a Team ID mismatch.

### Step 8 — Put it on the iPhone

- **Ad Hoc:** download the `.ipa`, then install it with Apple Configurator, Xcode (**Window → Devices and Simulators**), or `xcrun devicectl device install app`.
- **TestFlight:** create the app in <https://appstoreconnect.apple.com> with bundle ID `com.csnlive.app`, then upload the `.ipa` with **Transporter** (free in the App Store). Add testers in **TestFlight**.

---

## Route B — Build with me, on the Mac itself

Use this for fast testing, or if you want me to make changes while you watch. A free Apple ID is enough, but the app stops after 7 days.

1. Install the **Freebuff** app on the Mac and sign in with the same account. Open the folder `csn-final-app` in it. Then I can run commands on that Mac.
2. Install the tools (one time):

   ```bash
   brew install --cask flutter
   brew install cocoapods
   ```

   Install **Xcode** from the App Store too (about 12 GB).

3. Clone and prepare:

   ```bash
   git clone https://github.com/Navaneeth006/csn-final-app.git
   cd csn-final-app/csn_live
   flutter pub get
   cd ios && pod install && cd ..
   ```

4. Open `ios/Runner.xcworkspace` in Xcode. Click **Runner → Signing & Capabilities**, tick **Automatically manage signing**, and pick your team. Add the Apple ID with **Add an Account**, and type the password and 2FA yourself.
5. Tell me **"Mac is ready"**. Then I run the build, the install and the checks, and I report errors.

Full detail: `docs/RUN_ON_MAC.md`.

---

## What the store needs later

The build is only half of the launch. For App Store review you also need:

- an App Store Connect app record with screenshots and a description (`docs/STORE_LISTING_DRAFT.md`);
- a public privacy policy URL (`docs/PRIVACY_POLICY_TEMPLATE.md` must be filled in and hosted);
- a support URL and contact email;
- one test Admin account for the reviewer, with a changed password;
- answers for App Privacy and the age rating.

## Short summary of what I need from you

| Item | Needed for | Where it comes from |
| --- | --- | --- |
| Apple Developer Program enrolled | Any signed build for TestFlight or the store | developer.apple.com |
| Team ID | GitHub Actions | Membership details |
| `distribution.p12` + its password | GitHub Actions | Keychain Access |
| `.mobileprovision` | GitHub Actions | Profiles |
| The 4 GitHub secrets added | GitHub Actions | copy-paste yourself |
| Freebuff installed on the Mac | Me building locally | this chat's download link |

Do the steps in order. Send me the Team ID and tell me when the secrets are in.
