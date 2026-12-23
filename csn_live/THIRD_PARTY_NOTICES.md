# Third-party software notices

CSN.Live uses open-source libraries. The in-app **Account access → Open-source licenses** page displays Flutter/Dart package notices available to the app. The owner must include the native-library notices required by the exact Android/iOS binaries in any public distribution.

Known media components in this project:

- **VideoLAN libVLC / MobileVLCKit**: LGPL 2.1 for libVLC as published by VideoLAN. Preserve the license and follow the applicable LGPL obligations for the exact library builds and linking method.
- **FFmpegKit Flutter Video variant** (`ffmpeg_kit_flutter_new_video`): package states LGPL 3.0 and that its Video variant excludes GPL codecs. Its bundled FFmpeg and third-party-library licenses vary with the prebuilt binaries. Include the exact `NOTICE.txt` and `LICENSES/` files distributed with the Android AAR and iOS binary download used by the release build.
- Flutter, Firebase, scanner, QR, image, video, and other packages retain their own licenses and notices.

Before commercial distribution, verify the exact versions and build configurations resolved by `pubspec.lock` and Gradle/CocoaPods, preserve upstream notices, publish corresponding source or another compliant source-access method where the relevant LGPL terms require it, and have the owner obtain legal review. This notice is a starting inventory, not a substitute for reviewing each bundled artifact.

Upstream references:

- [VideoLAN libVLC](https://images.videolan.org/vlc/libvlc.html)
- [FFmpeg licensing and compliance checklist](https://ffmpeg.org/legal.html)
- [FFmpegKit Flutter Video package](https://pub.dev/packages/ffmpeg_kit_flutter_new_video)
