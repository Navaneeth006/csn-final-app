import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Supply these non-secret Firebase application identifiers at build time.
/// Example values are intentionally blank until the owner's Firebase project
/// is connected. See FIREBASE_SETUP.md in the release package.
class CsnFirebaseOptions {
  static const _apiKey = String.fromEnvironment('CSN_FB_API_KEY');
  static const _senderId = String.fromEnvironment('CSN_FB_SENDER_ID');
  static const _projectId = String.fromEnvironment('CSN_FB_PROJECT_ID');
  static const _storageBucket = String.fromEnvironment('CSN_FB_STORAGE_BUCKET');
  static const _androidAppId = String.fromEnvironment('CSN_FB_ANDROID_APP_ID');
  static const _iosApiKey = String.fromEnvironment('CSN_FB_IOS_API_KEY');
  static const _iosAppId = String.fromEnvironment('CSN_FB_IOS_APP_ID');
  static const _webAppId = String.fromEnvironment('CSN_FB_WEB_APP_ID');
  static const _authDomain = String.fromEnvironment('CSN_FB_AUTH_DOMAIN');

  static FirebaseOptions? get currentPlatform {
    if (_apiKey.isEmpty || _senderId.isEmpty || _projectId.isEmpty) return null;
    final appId = switch (defaultTargetPlatform) {
      TargetPlatform.android => _androidAppId,
      TargetPlatform.iOS => _iosAppId,
      TargetPlatform.windows ||
      TargetPlatform.macOS ||
      TargetPlatform.linux => _webAppId,
      _ => '',
    };
    if (appId.isEmpty) return null;
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    return FirebaseOptions(
      apiKey: isIos && _iosApiKey.isNotEmpty ? _iosApiKey : _apiKey,
      appId: appId,
      messagingSenderId: _senderId,
      projectId: _projectId,
      storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
      authDomain: _authDomain.isEmpty ? null : _authDomain,
      iosBundleId: defaultTargetPlatform == TargetPlatform.iOS
          ? 'com.csnlive.app'
          : null,
    );
  }
}
