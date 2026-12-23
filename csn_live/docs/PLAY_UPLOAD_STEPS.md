# Google Play upload steps

The signed files are built by GitHub Actions (workflow **Android signed build**).
Download the run artifacts, or the `android-play-upload.zip` file from the GitHub Release.

## What is in the zip

| File | Use |
| --- | --- |
| `csn-live-release.aab` | Upload this to Google Play Console. |
| `SHA256SUMS.txt` | File checksums. Compare them after download. |
| `store/` | Listing draft, release checklist, privacy policy template, these steps. |

The run artifacts (and the GitHub Release) also hold
`csn-live-release-arm64.apk`. Install that file on a 64-bit test Android phone.
It is not in the zip; Play does not need an APK.

## Steps

1. Check that `csn_live/firebase_defines.json` in the build has the owner's new
   Firebase project values. A build with empty values cannot sign in.
2. Download the zip from the latest successful **Android signed build** run.
3. Confirm the file checksums with `sha256sum -c SHA256SUMS.txt`.
4. Install `csn-live-release-arm64.apk` on a real 64-bit Android phone. Open the
   app, sign in with the Admin account, and test the camera and recording flow.
5. In Google Play Console, create the app with the package name
   `com.csnlive.app` (if it does not exist yet).
6. Complete **Store listing**, **Data safety**, **Content rating**,
   **Target audience**, **App access** (give the reviewer a test Admin account),
   and the privacy policy URL.
7. Upload `csn-live-release.aab` to **Internal testing** first. Install it through
   the Play test link and check it again.
8. New personal developer accounts must run a **Closed test with 12 testers for
   14 days** before production is unlocked. Organization accounts skip this step.
9. Roll out to **Production**. Increase the version code in `csn_live/pubspec.yaml`
   for every new upload.

## Keep these safe

- The upload key (`csn-upload-key.jks`) and its passwords are not in this zip.
  Keep them in a password manager. Losing the key blocks all future Play updates.
- Never upload the upload key, `key.properties`, or the service-account key to
  GitHub or to a public folder.
