import 'package:flutter_test/flutter_test.dart';
import 'package:csn_live/camera_config.dart';

void main() {
  group('isStreamAddress', () {
    test('accepts supported camera protocols', () {
      for (final address in [
        'rtsp://192.168.1.10:554/stream',
        'rtsps://camera.example/live',
        'rtmp://camera.example/live',
        'rtmps://camera.example/live',
        'http://camera.example/live.m3u8',
        'https://camera.example/live.m3u8',
      ]) {
        expect(isStreamAddress(address), isTrue, reason: address);
      }
    });

    test('rejects links without a supported scheme and host', () {
      for (final address in [
        '',
        '192.168.1.10:554/stream',
        'ftp://camera.example/stream',
        'rtsp:///stream',
      ]) {
        expect(isStreamAddress(address), isFalse, reason: address);
      }
    });
  });

  group('CameraConfig QR', () {
    test('round trips a camera link, overlay, size, and watermark setting', () {
      const config = CameraConfig(
        name: 'Table 1',
        rtspUrl: 'rtsp://192.168.1.10:554/stream',
        overlayUrl: 'https://overlay.example/scorebug',
        overlayScale: .65,
        watermarkEnabled: false,
      );

      final decoded = CameraConfig.decodeQr(config.encodeQr());

      expect(decoded, isNotNull);
      expect(decoded!.name, config.name);
      expect(decoded.rtspUrl, config.rtspUrl);
      expect(decoded.overlayUrl, config.overlayUrl);
      expect(decoded.overlayScale, config.overlayScale);
      expect(decoded.watermarkEnabled, isFalse);
    });

    test('accepts a raw stream link for older printed labels', () {
      final decoded = CameraConfig.decodeQr(
        'rtsp://192.168.1.10:554/stream',
      );

      expect(decoded, isNotNull);
      expect(decoded!.name, 'Camera');
      expect(decoded.rtspUrl, 'rtsp://192.168.1.10:554/stream');
    });

    test('rejects another app label and invalid stream or overlay links', () {
      expect(
        CameraConfig.decodeQr(
          '{"app":"other","rtsp":"rtsp://camera.example/live"}',
        ),
        isNull,
      );
      expect(
        CameraConfig.decodeQr(
          '{"app":"rtspv2","rtsp":"ftp://camera.example/live"}',
        ),
        isNull,
      );
      expect(
        CameraConfig.decodeQr(
          '{"app":"rtspv2","rtsp":"rtsp://camera.example/live",'
          '"overlay":"ftp://overlay.example/page"}',
        ),
        isNull,
      );
    });

    test('clamps overlay size from QR data', () {
      final decoded = CameraConfig.decodeQr(
        '{"app":"rtspv2","rtsp":"rtsp://camera.example/live",'
        '"overlayScale":2}',
      );

      expect(decoded?.overlayScale, 1.0);
    });
  });
}
