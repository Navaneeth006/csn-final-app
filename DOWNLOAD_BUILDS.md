# Build and download CSN.Live

Use these GitHub Actions to build the current source and download its app files.
Sign in to GitHub with access to this repository before starting a build.

## Android APK and Play Store files

1. Open [Android signed build](https://github.com/Navaneeth006/csn-final-app/actions/workflows/android-release.yml).
2. Select **Run workflow** and leave **Publish a GitHub Release** off for a private build, or turn it on to publish a release.
3. Open the completed run and download the `csn-live-android-signed` artifact. It contains the arm64 APK, AAB, checksums and Play Store package.

The Android workflow requires the repository's four Android signing secrets. A tag beginning with `android-` also builds and publishes a GitHub Release automatically.

## iOS IPA

For an IPA that can be re-signed and sideloaded:

1. Open [iOS unsigned IPA](https://github.com/Navaneeth006/csn-final-app/actions/workflows/ios-unsigned-release.yml).
2. Select **Run workflow** and optionally enable **Publish a GitHub Release**.
3. Download `csn-live-ios-unsigned` from the completed run, or open its GitHub Release to download the IPA directly.

The unsigned IPA cannot install directly on an iPhone. Follow `IOS_INSTALL_STEPS.txt` packaged with it to sign and sideload it.

For TestFlight or App Store distribution, use [iOS signed IPA](https://github.com/Navaneeth006/csn-final-app/actions/workflows/ios-ipa.yml). It needs the Apple signing certificate, provisioning profile and team ID configured as repository secrets. Select an export method that matches the profile. The completed run's `csn-live-signed-ipa` artifact contains the signed IPA.

## Current published downloads

- [Latest Android release](https://github.com/Navaneeth006/csn-final-app/releases/tag/android-19) — signed arm64 APK, AAB, checksum and Play Store package.
- [Latest iOS release](https://github.com/Navaneeth006/csn-final-app/releases/tag/ios-11) — unsigned IPA and install instructions.

New releases appear here after their GitHub Actions builds finish successfully.
