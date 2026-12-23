import 'dart:convert';

/// Schemes the native player (LibVLC) can open.
const streamSchemes = {'rtsp', 'rtsps', 'rtmp', 'rtmps', 'http', 'https'};

bool isStreamAddress(String value) {
  final uri = Uri.tryParse(value.trim());
  return uri != null &&
      uri.host.isNotEmpty &&
      streamSchemes.contains(uri.scheme.toLowerCase());
}

class CameraConfig {
  const CameraConfig({
    required this.name,
    required this.rtspUrl,
    this.overlayUrl = '',
    this.overlayScale = 1.0,
    this.watermarkEnabled = true,
  });

  final String name;
  final String rtspUrl;
  final String overlayUrl;
  final double overlayScale;
  final bool watermarkEnabled;

  static CameraConfig? decodeQr(String raw) {
    final value = raw.trim();
    if (isStreamAddress(value)) {
      return CameraConfig(name: 'Camera', rtspUrl: value);
    }
    try {
      final data = jsonDecode(value);
      if (data is! Map<String, dynamic> ||
          !const {'rtspv2', 'csn.live'}.contains(data['app'])) {
        return null;
      }
      final camera = data['rtsp'] as String?;
      final overlay = data['overlay'] as String? ?? '';
      final name = data['name'] as String? ?? 'Camera';
      if (camera == null || !isStreamAddress(camera)) return null;
      if (overlay.isNotEmpty) {
        final overlayUri = Uri.tryParse(overlay);
        if (overlayUri == null ||
            overlayUri.host.isEmpty ||
            !const {
              'http',
              'https',
            }.contains(overlayUri.scheme.toLowerCase())) {
          return null;
        }
      }
      final scale = (data['overlayScale'] as num?)?.toDouble() ?? 1.0;
      return CameraConfig(
        name: name,
        rtspUrl: camera,
        overlayUrl: overlay,
        overlayScale: scale.clamp(.35, 1.0),
        watermarkEnabled: data['watermark'] as bool? ?? true,
      );
    } catch (_) {
      return null;
    }
  }

  String encodeQr() => jsonEncode({
    'app': 'rtspv2',
    'version': 2,
    'name': name,
    'rtsp': rtspUrl,
    'overlay': overlayUrl,
    'overlayScale': overlayScale,
    'watermark': watermarkEnabled,
  });
}
