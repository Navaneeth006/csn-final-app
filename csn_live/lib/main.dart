import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';
import 'package:ffmpeg_kit_flutter_new_video/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_video/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_video/return_code.dart';

import 'camera_config.dart';
import 'crash_log.dart';
import 'csn_live_app.dart';
import 'csn_firebase_backend.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await CrashLog.init();
  // Show a friendly message in place of a blank or red error screen.
  ErrorWidget.builder = (details) => const AppErrorView();
  try {
    await CsnFirebaseBackend.initialize();
  } catch (error, stack) {
    CrashLog.record('startup', error, stack);
    rethrow;
  }
  runApp(const RtspStreamerApp());
}

class AppErrorView extends StatelessWidget {
  const AppErrorView({super.key});

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Material(
      color: const Color(0xFF090909),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: Color(0xFFFFB8B8),
                size: 42,
              ),
              const SizedBox(height: 14),
              const Text(
                'This screen had a problem.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Go back and try again. Connect the phone to the same Wi-Fi as the camera. If it still does not work, contact CSN.Live support.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              TextButton(
                onPressed: () => unawaited(CrashLog.share()),
                child: const Text('Send app log to support'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class RtspStreamerApp extends StatelessWidget {
  const RtspStreamerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'CSN.Live',
    navigatorKey: _rootNavigatorKey,
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFE32636),
        brightness: Brightness.dark,
        surface: const Color(0xFF171717),
      ),
      scaffoldBackgroundColor: const Color(0xFF090909),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF090909),
        foregroundColor: Color(0xFFF5F5F5),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF171717),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF343434)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE32636), width: 1.5),
        ),
      ),
    ),
    home: CsnLiveHome(
      onRecordings: () {
        _rootNavigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => const RecordingsPage()),
        );
      },
      onScan: () async {
        final navigator = _rootNavigatorKey.currentState;
        if (navigator == null) return;
        await navigator.push<void>(
          MaterialPageRoute(builder: (_) => const QrScannerPage()),
        );
      },
    ),
  );
}

class StreamerHomePage extends StatefulWidget {
  const StreamerHomePage({super.key});
  @override
  State<StreamerHomePage> createState() => _StreamerHomePageState();
}

class _StreamerHomePageState extends State<StreamerHomePage> {
  static const _storage = FlutterSecureStorage();
  final _urlController = TextEditingController();
  final _overlayController = TextEditingController();
  bool _openedScanner = false;

  @override
  void initState() {
    super.initState();
    _overlayController.text =
        'https://csnlive.ai.studio/scorebug/comp-yuvrock-707/1/broadcast-bar?pos=bottom-center&clock=1&meta=1';
    unawaited(_loadLastAddress());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_openedScanner) {
        _openedScanner = true;
        unawaited(_scanAndOpen());
      }
    });
  }

  Future<void> _loadLastAddress() async {
    try {
      _urlController.text = await _storage.read(key: 'last_rtsp_address') ?? '';
    } catch (_) {}
  }

  Future<void> _scanAndOpen() async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const QrScannerPage()));
  }

  Future<void> _openCamera(CameraConfig config) async {
    if (!isStreamAddress(config.rtspUrl)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a full camera link. RTSP, RTSPS, RTMP, RTMPS and HLS (http/https) work.',
          ),
        ),
      );
      return;
    }
    if (config.overlayUrl.trim().isNotEmpty) {
      final overlayUri = Uri.tryParse(config.overlayUrl.trim());
      if (overlayUri == null ||
          overlayUri.host.isEmpty ||
          !const {'http', 'https'}.contains(overlayUri.scheme.toLowerCase())) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'The OBS overlay must be a complete HTTP or HTTPS page link.',
            ),
          ),
        );
        return;
      }
    }
    final normalized = config.rtspUrl.trim();
    _urlController.text = normalized;
    _overlayController.text = config.overlayUrl;
    try {
      await _storage.write(key: 'last_rtsp_address', value: normalized);
    } catch (_) {}
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CameraPage(
          config: CameraConfig(
            name: config.name,
            rtspUrl: normalized,
            overlayUrl: config.overlayUrl,
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    _overlayController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const _BrandTitle(),
      actions: [
        IconButton(
          tooltip: 'Camera setup',
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const CameraSetupPage())),
          icon: const Icon(Icons.settings_outlined, color: Color(0xFFE32636)),
        ),
        IconButton(
          tooltip: 'Recordings',
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const RecordingsPage())),
          icon: const Icon(Icons.video_library_outlined),
        ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: const Color(0xFF171717),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFF303030)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Open a live camera',
                  style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Scan the camera label, or paste its link. The phone and the camera must be on networks that can reach each other.',
                  style: TextStyle(color: Color(0xFFAAAAAA), height: 1.45),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _scanAndOpen,
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    label: const Text('Scan camera QR'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE32636),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const Center(
                  child: Text(
                    'OR PASTE THE ADDRESS',
                    style: TextStyle(
                      color: Color(0xFF777777),
                      fontSize: 11,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'Camera stream link',
                    hintText: 'rtsp://192.168.1.20:554/stream',
                    helperText:
                        'RTSP, RTMP, and HLS (http/https .m3u8) links work.',
                    prefixIcon: Icon(Icons.link_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _overlayController,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'OBS browser overlay URL (optional)',
                    hintText: 'https://…',
                    prefixIcon: Icon(Icons.layers_outlined),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _openCamera(
                      CameraConfig(
                        name: 'Camera',
                        rtspUrl: _urlController.text,
                        overlayUrl: _overlayController.text.trim(),
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Open live feed'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const _InfoPanel(
            icon: Icons.shield_outlined,
            text:
                'The camera address is stored securely on this phone. This app connects directly to the camera; it does not use a cloud relay.',
          ),
        ],
      ),
    ),
  );
}

class CameraPage extends StatefulWidget {
  const CameraPage({super.key, required this.config});
  final CameraConfig config;
  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> {
  final _playerKey = GlobalKey<RtspPlayerViewState>();
  final _overlayKey = GlobalKey<BrowserOverlayState>();
  static const _service = MethodChannel('csn_live/recording_service');
  bool _live = false, _recording = false, _muted = false, _saving = false;
  bool _overlayReady = false;
  String? _overlayError;
  double _ratio = 16 / 9;
  double _videoWidth = 0;
  late double _overlayScale;
  late bool _watermarkEnabled;
  DateTime? _startedAt;
  Directory? _session;
  Timer? _timer;
  String? _error;

  @override
  void initState() {
    super.initState();
    _overlayScale = widget.config.overlayScale.clamp(.35, 1.0);
    _watermarkEnabled = widget.config.watermarkEnabled;
  }

  Future<void> _showOverlaySize() async {
    var value = _overlayScale;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF191919),
      builder: (context) => StatefulBuilder(
        builder: (context, updateSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Overlay size',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text('${(value * 100).round()}%'),
                ],
              ),
              Slider(
                value: value,
                min: .35,
                max: 1,
                divisions: 13,
                activeColor: const Color(0xFFE32636),
                onChanged: (v) {
                  value = v;
                  updateSheet(() {});
                  if (mounted) setState(() => _overlayScale = v);
                },
              ),
              const Text(
                'The saved recording uses this same size.',
                style: TextStyle(color: Colors.white60),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRecordingSafety() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Recording and connection safety',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              const Text(
                'More than one phone can scan the same label. Each phone opens its own camera connection and saves its own recording. The camera and Wi-Fi must support all connected phones; otherwise a phone may buffer or fail to connect.',
              ),
              const SizedBox(height: 12),
              const Text(
                'On Android, a foreground recording service keeps the CPU and Wi-Fi awake while the screen is locked or CSN.Live is in the background. Keep the recording notification visible; its Stop button also ends the recording.',
              ),
              const SizedBox(height: 12),
              const Text(
                'Calls or network interruptions can pause the camera feed or overlay and cause gaps. Return to CSN.Live and stop the recording to finalize the saved clip. Shutting down the phone, force-stopping CSN.Live, or losing power can interrupt a file; no app can guarantee recording through those events.',
              ),
              const SizedBox(height: 12),
              const Text(
                'After a successful recording, CSN.Live keeps its local copy and saves another copy to the phone gallery. The gallery copy is made when recording finishes.',
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _onPlayerEvent(Map<dynamic, dynamic> event) {
    if (!mounted) return;
    final stoppedByNative =
        event['type'] == 'recording' && event['active'] != true && _recording;
    setState(() {
      switch (event['type']) {
        case 'connecting':
          _live = false;
          _error = null;
          break;
        case 'playing':
          // LibVLC's Playing state can also describe audio-only playback or a
          // stream whose video decoder has not produced a picture yet.
          break;
        case 'videoOutput':
          _live = true;
          _error = null;
          final w = (event['width'] as num?)?.toDouble() ?? 0;
          final h = (event['height'] as num?)?.toDouble() ?? 0;
          if (w > 0) _videoWidth = w;
          if (w > 0 && h > 0) _ratio = w / h;
          break;
        case 'videoOutputLost':
          if (_live) {
            _live = false;
            _error =
                'The camera stopped sending video. Try the connection again.';
          }
          break;
        case 'recording':
          _recording = event['active'] == true;
          break;
        case 'error':
          _live = false;
          _error = event['message'] as String? ?? 'Camera stream error.';
          break;
        case 'disconnected':
          _live = false;
          break;
      }
    });
    if (event['type'] == 'error') {
      CrashLog.trace('camera stream error: $_error');
    }
    if (stoppedByNative) {
      scheduleMicrotask(() {
        if (_session != null && _startedAt != null) {
          unawaited(_finishRecording());
        }
      });
    }
  }

  Future<void> _toggleRecording() async {
    if (_recording) return _finishRecording();
    if (!_live) {
      setState(
        () => _error = 'Wait for the camera to connect before recording.',
      );
      return;
    }
    try {
      final docs = await getApplicationDocumentsDirectory();
      final session = Directory(
        '${docs.path}/recordings/session_${DateTime.now().millisecondsSinceEpoch}',
      );
      final cameraDir = Directory('${session.path}/camera');
      await cameraDir.create(recursive: true);
      if (widget.config.overlayUrl.isNotEmpty) {
        if (!_overlayReady) {
          throw StateError(
            _overlayError ?? 'Wait for the OBS overlay to finish loading.',
          );
        }
        await _overlayKey.currentState?.startCapture(session.path);
      }
      final ok =
          await _playerKey.currentState?.startRecording(cameraDir.path) ??
          false;
      if (!ok) throw StateError('LibVLC could not start camera recording.');
      CrashLog.trace('recording: camera capture started');
      if (Platform.isAndroid) {
        await _service.invokeMethod<bool>('start', {'directory': session.path});
      }
      if (!mounted) return;
      setState(() {
        _session = session;
        _recording = true;
        _startedAt = DateTime.now();
        _error = null;
      });
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _startedAt == null) return;
        if (DateTime.now().difference(_startedAt!) >=
            const Duration(minutes: 60)) {
          unawaited(_finishRecording());
        } else {
          setState(() {});
        }
      });
    } catch (e) {
      CrashLog.record('recording start', e);
      try {
        await _overlayKey.currentState?.stopCapture();
      } catch (_) {}
      await _playerKey.currentState?.stopRecording();
      if (Platform.isAndroid) {
        try {
          await _service.invokeMethod<void>('stop');
        } catch (_) {}
      }
      if (mounted) {
        final message = '$e'.replaceFirst('Bad state: ', '');
        if (message.toLowerCase().contains('overlay')) {
          setState(() {
            _overlayReady = false;
            _overlayError = message;
            _error = null;
          });
        } else {
          setState(() => _error = 'Could not start recording: $message');
        }
      }
    }
  }

  Future<void> _finishRecording() async {
    if (_saving || _session == null || (!_recording && _startedAt == null)) {
      return;
    }
    _saving = true;
    File? pendingOutput;
    _timer?.cancel();
    try {
      final session = _session;
      if (session == null) throw StateError('Recording folder is missing.');
      await _playerKey.currentState?.stopRecording();
      if (Platform.isAndroid) {
        try {
          await _service.invokeMethod<void>('stop');
        } catch (_) {}
      }
      final frameCount = await _overlayKey.currentState?.stopCapture() ?? 0;
      if (widget.config.overlayUrl.isNotEmpty && frameCount == 0) {
        throw StateError(
          'The OBS overlay did not produce any video frames. Reload the overlay and record again.',
        );
      }
      final cameraDir = Directory('${session.path}/camera');
      final sources = cameraDir.existsSync()
          ? cameraDir.listSync().whereType<File>().toList()
          : <File>[];
      sources.sort(
        (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
      );
      if (sources.isEmpty) {
        throw StateError('LibVLC did not create a camera recording file.');
      }
      final source = sources.firstWhere(
        (file) => file.lengthSync() > 0,
        orElse: () => throw StateError('The camera recording file is empty.'),
      );
      await _waitForSourceToStopGrowing(source);
      CrashLog.trace(
        'recording: camera file ready (${source.lengthSync()} bytes)',
      );
      final recordingId = DateTime.now().millisecondsSinceEpoch;
      final output = '${session.path}/CSNLive_$recordingId.mp4';
      final stagingOutput = File('${session.path}/.pending_$recordingId.mp4');
      pendingOutput = stagingOutput;
      final hasFrames =
          frameCount > 0 &&
          File('${session.path}/frame_000000.png').existsSync();
      String? watermarkPath;
      if (_watermarkEnabled) {
        final watermark = await rootBundle.load('assets/csn_live_logo.png');
        final file = File('${session.path}/csn_live_watermark.png');
        await file.writeAsBytes(watermark.buffer.asUint8List(), flush: true);
        watermarkPath = file.path;
      }
      final scale = _overlayScale.toStringAsFixed(2);
      // The preview scales the overlay view, which spans the camera picture, so
      // the recording sizes the overlay to the same fraction of the camera's own
      // width instead of a fraction of the captured overlay frame.
      final overlayWidth = (_videoWidth * _overlayScale / 2).floor() * 2;
      final filters = <String>[];
      var inputIndex = 1;
      if (hasFrames) {
        filters.add(
          overlayWidth >= 2
              ? '[$inputIndex:v]scale=w=$overlayWidth:h=-2[obs]'
              : '[$inputIndex:v]scale=iw*$scale:ih*$scale[obs]',
        );
        filters.add(
          '[0:v][obs]overlay=(main_w-overlay_w)/2:main_h-overlay_h:format=auto[base]',
        );
        inputIndex++;
      } else {
        filters.add('[0:v]null[base]');
      }
      if (watermarkPath != null) {
        filters.add('[$inputIndex:v]scale=240:-1[brand]');
        filters.add(
          '[base][brand]overlay=main_w-overlay_w-24:24:format=auto,scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p[vout]',
        );
      } else {
        filters.add(
          '[base]scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p[vout]',
        );
      }
      final args = <String>['-y', '-i', source.path];
      if (hasFrames) {
        args.addAll([
          '-framerate',
          '5',
          '-start_number',
          '0',
          '-i',
          '${session.path}/frame_%06d.png',
        ]);
      }
      if (watermarkPath != null) args.addAll(['-i', watermarkPath]);
      args.addAll([
        '-filter_complex',
        filters.join(';'),
        '-map',
        '[vout]',
        '-map',
        '0:a?',
        '-c:v',
        Platform.isAndroid ? 'h264_mediacodec' : 'mpeg4',
        if (Platform.isAndroid) ...[
          '-b:v',
          '6M',
          '-maxrate',
          '8M',
          '-bufsize',
          '12M',
          '-g',
          '50',
        ] else ...[
          '-q:v',
          '4',
        ],
        '-pix_fmt',
        'yuv420p',
        '-c:a',
        'aac',
        '-b:a',
        '128k',
        '-shortest',
        '-movflags',
        '+faststart',
        stagingOutput.path,
      ]);
      final ffmpeg = await FFmpegKit.executeWithArguments(args);
      if (!ReturnCode.isSuccess(await ffmpeg.getReturnCode())) {
        final details = (await ffmpeg.getOutput() ?? '').trim();
        throw StateError(
          'Could not encode the camera and overlay as a playable video.'
          '${details.isEmpty ? '' : ' $details'}',
        );
      }
      final rendered = stagingOutput;
      if (!await rendered.exists() || await rendered.length() == 0) {
        throw StateError('Video composition returned an empty file.');
      }
      await _verifyPlayableRecording(rendered.path);
      final completed = await rendered.rename(output);
      CrashLog.trace(
        'recording: finalized in app library (${await completed.length()} bytes)',
      );
      var gallerySaved = true;
      try {
        await Gal.putVideo(output, album: 'CSN.Live');
        CrashLog.trace('recording: copied to device gallery');
      } catch (error) {
        gallerySaved = false;
        CrashLog.record('recording gallery copy', error);
      }
      if (mounted) {
        setState(() {
          _recording = false;
          _startedAt = null;
          _error = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              gallerySaved
                  ? 'Recording saved to CSN.Live and your gallery.'
                  : 'Recording saved in CSN.Live. Gallery copy failed; retry it from the library.',
            ),
          ),
        );
      }
    } catch (e) {
      CrashLog.record('recording finalize', e);
      try {
        if (pendingOutput != null && await pendingOutput.exists()) {
          await pendingOutput.delete();
        }
      } catch (cleanupError) {
        CrashLog.record('recording temporary cleanup', cleanupError);
      }
      if (mounted) {
        setState(() {
          _recording = false;
          _startedAt = null;
          _error =
              'Recording stopped, but the video could not be finalized: $e';
        });
      }
    } finally {
      _saving = false;
    }
  }

  Future<void> _waitForSourceToStopGrowing(File source) async {
    int? previousSize;
    var stableReads = 0;
    for (var attempt = 0; attempt < 20; attempt++) {
      if (!await source.exists()) {
        throw StateError('The camera recording file disappeared while stopping.');
      }
      final size = await source.length();
      if (size > 0 && size == previousSize) {
        stableReads++;
        if (stableReads >= 3) return;
      } else {
        stableReads = 0;
      }
      previousSize = size;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    throw StateError('The camera recording file did not finish writing. Try again.');
  }

  Future<void> _verifyPlayableRecording(String path) async {
    final probe = await FFprobeKit.executeWithArguments([
      '-v',
      'error',
      '-select_streams',
      'v:0',
      '-show_entries',
      'stream=codec_name,width,height',
      '-of',
      'json',
      path,
    ]);
    if (!ReturnCode.isSuccess(await probe.getReturnCode())) {
      throw StateError('The saved video has no readable video track.');
    }
    final probeOutput = await probe.getOutput() ?? '';
    final parsed = jsonDecode(probeOutput) as Map<String, dynamic>;
    final streams = parsed['streams'] as List<dynamic>? ?? const [];
    if (streams.isEmpty) {
      throw StateError('The saved video has no readable video track.');
    }
    final video = streams.first as Map<String, dynamic>;
    final width = video['width'] as int? ?? 0;
    final height = video['height'] as int? ?? 0;
    if (width < 2 || height < 2) {
      throw StateError('The saved video has invalid picture dimensions.');
    }

    final decode = await FFmpegKit.executeWithArguments([
      '-v',
      'error',
      '-i',
      path,
      '-frames:v',
      '1',
      '-f',
      'null',
      '-',
    ]);
    if (!ReturnCode.isSuccess(await decode.getReturnCode())) {
      throw StateError('The saved video could not decode its first picture.');
    }
    CrashLog.trace(
      'recording: verified ${video['codec_name']} ${width}x$height',
    );
  }

  String _elapsed() {
    final start = _startedAt;
    if (start == null) return '';
    final d = DateTime.now().difference(start);
    return '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')} / 60:00';
  }

  Future<void> _toggleMute() async {
    final next = !_muted;
    await _playerKey.currentState?.setMuted(next);
    if (mounted) setState(() => _muted = next);
  }

  Future<void> _disconnect() async {
    await _playerKey.currentState?.disconnect();
    if (mounted) setState(() => _live = false);
  }

  Future<void> _retryCamera() async {
    if (!mounted) return;
    CrashLog.trace('camera: Try again tapped');
    setState(() {
      _error = null;
      _live = false;
    });
    await _playerKey.currentState?.reconnect();
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_recording) unawaited(_finishRecording());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: _ratio,
            child: Stack(
              fit: StackFit.expand,
              children: [
                RtspPlayerView(
                  key: _playerKey,
                  address: widget.config.rtspUrl,
                  onEvent: _onPlayerEvent,
                ),
                if (widget.config.overlayUrl.isNotEmpty)
                  IgnorePointer(
                    child: Transform.scale(
                      scale: _overlayScale,
                      alignment: Alignment.bottomCenter,
                      child: BrowserOverlay(
                        key: _overlayKey,
                        url: widget.config.overlayUrl,
                        onReady: (ready) {
                          if (mounted) {
                            setState(() {
                              _overlayReady = ready;
                              if (ready) _overlayError = null;
                            });
                          }
                        },
                        onError: (message) {
                          if (mounted) {
                            setState(() {
                              _overlayReady = false;
                              _overlayError = message;
                            });
                          }
                        },
                      ),
                    ),
                  ),
                if (_watermarkEnabled)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: IgnorePointer(
                      child: Image.asset(
                        'assets/csn_live_logo.png',
                        width: 72,
                        height: 42,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (!_live && _error == null)
          Center(
            child: Text(
              _error ?? 'Connecting to ${widget.config.name}…',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
          ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    _LiveBadge(
                      live: _live,
                      recording: _recording,
                      failed: _error != null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.config.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (widget.config.overlayUrl.isNotEmpty && !_recording)
                      IconButton.filledTonal(
                        tooltip: 'Resize overlay',
                        onPressed: _showOverlaySize,
                        icon: const Icon(Icons.open_in_full_rounded),
                      ),
                    if (_recording)
                      IconButton.filledTonal(
                        tooltip: 'Recording safety',
                        onPressed: _showRecordingSafety,
                        icon: const Icon(Icons.info_outline_rounded),
                      ),
                    if (_recording)
                      Text(
                        _elapsed(),
                        style: const TextStyle(color: Colors.white),
                      ),
                    if (!_recording)
                      IconButton.filledTonal(
                        onPressed: _toggleMute,
                        tooltip: _muted ? 'Unmute' : 'Mute',
                        icon: Icon(_muted ? Icons.volume_off : Icons.volume_up),
                      ),
                    if (!_recording)
                      IconButton.filledTonal(
                        onPressed: _disconnect,
                        icon: const Icon(Icons.close_rounded),
                      ),
                  ],
                ),
                if (_error != null)
                  Flexible(
                    child: SingleChildScrollView(
                      child: _ErrorPanel(
                        message: _error!,
                        onRetry: _retryCamera,
                      ),
                    ),
                  ),
                if (widget.config.overlayUrl.isNotEmpty && !_overlayReady)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _overlayError ??
                            'Loading OBS overlay… recording unlocks when it is ready.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      if (_overlayError != null && !_recording)
                        TextButton.icon(
                          onPressed: () async {
                            setState(() {
                              _overlayError = null;
                              _overlayReady = false;
                            });
                            try {
                              await _overlayKey.currentState?.reload();
                            } catch (error) {
                              if (mounted) {
                                setState(() => _overlayError = '$error');
                              }
                            }
                          },
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Reload overlay'),
                        ),
                    ],
                  ),
                FilledButton.icon(
                  onPressed: _recording
                      ? _finishRecording
                      : (_live &&
                                (widget.config.overlayUrl.isEmpty ||
                                    _overlayReady)
                            ? _toggleRecording
                            : null),
                  icon: Icon(
                    _recording
                        ? Icons.stop_rounded
                        : Icons.fiber_manual_record_rounded,
                  ),
                  label: Text(
                    _recording
                        ? (_saving ? 'Saving…' : 'Stop and save')
                        : 'Record video',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFE32636),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class BrowserOverlay extends StatefulWidget {
  const BrowserOverlay({
    super.key,
    required this.url,
    required this.onReady,
    required this.onError,
  });
  final String url;
  final ValueChanged<bool> onReady;
  final ValueChanged<String> onError;
  @override
  State<BrowserOverlay> createState() => BrowserOverlayState();
}

class BrowserOverlayState extends State<BrowserOverlay> {
  MethodChannel? _methods;
  StreamSubscription<dynamic>? _subscription;
  int _frames = 0;
  Future<void> _created(int id) async {
    _methods = MethodChannel('csn_live/overlay/$id');
    _subscription = EventChannel('csn_live/overlay_events/$id')
        .receiveBroadcastStream()
        .listen((e) {
          if (e is Map && mounted) {
            if (e['type'] == 'loaded') widget.onReady(true);
            if (e['type'] == 'captureError' || e['type'] == 'loadError') {
              widget.onReady(false);
              widget.onError(
                e['message'] as String? ?? 'The OBS overlay could not load.',
              );
            }
          }
        });
    try {
      await _methods?.invokeMethod<bool>('load', {'url': widget.url});
    } catch (error) {
      if (mounted) widget.onError('Could not open the OBS overlay: $error');
    }
  }

  Future<void> reload() async {
    widget.onReady(false);
    await _methods?.invokeMethod<bool>('load', {'url': widget.url});
  }

  Future<void> startCapture(String directory) async {
    _frames = 0;
    final started = await _methods?.invokeMethod<bool>('startCapture', {
      'directory': directory,
    });
    if (started != true) {
      throw StateError('The OBS overlay is not ready to record.');
    }
    for (var attempt = 0; attempt < 20; attempt++) {
      final count = await _methods?.invokeMethod<int>('captureFrameCount') ?? 0;
      if (count > 0) return;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    throw StateError(
      'The OBS overlay loaded but did not capture a frame. Reload it and try again.',
    );
  }

  Future<int> stopCapture() async {
    final result = await _methods?.invokeMapMethod<String, dynamic>(
      'stopCapture',
    );
    _frames = (result?['count'] as num?)?.toInt() ?? 0;
    return _frames;
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (Platform.isAndroid) {
      return AndroidView(
        viewType: 'csn_live/browser_overlay',
        onPlatformViewCreated: _created,
        creationParamsCodec: const StandardMessageCodec(),
      );
    }
    return UiKitView(
      viewType: 'csn_live/browser_overlay',
      onPlatformViewCreated: _created,
      creationParamsCodec: const StandardMessageCodec(),
    );
  }
}

class _RecordingEntry {
  const _RecordingEntry({required this.file, required this.stat});

  final File file;
  final FileStat stat;
}

class RecordingsPage extends StatefulWidget {
  const RecordingsPage({super.key});
  @override
  State<RecordingsPage> createState() => _RecordingsPageState();
}

class _RecordingsPageState extends State<RecordingsPage> {
  late Future<List<_RecordingEntry>> _files;
  final Set<String> _selectedPaths = {};
  bool _selectionMode = false;

  List<File> get _selectedFiles =>
      _selectedPaths.map((path) => File(path)).toList(growable: false);

  @override
  void initState() {
    super.initState();
    _files = _loadFiles();
  }

  Future<List<_RecordingEntry>> _loadFiles() async {
    final documents = await getApplicationDocumentsDirectory();
    final folder = Directory(
      '${documents.path}${Platform.pathSeparator}recordings',
    );
    if (!await folder.exists()) return const [];
    final candidates = await folder
        .list(recursive: true)
        .where(
          (entity) =>
              entity is File &&
              entity.path.toLowerCase().endsWith('.mp4') &&
              entity.uri.pathSegments.last.startsWith('CSNLive_'),
        )
        .cast<File>()
        .toList();
    final entries = <_RecordingEntry>[];
    for (final file in candidates) {
      try {
        final stat = await file.stat();
        if (stat.type == FileSystemEntityType.file && stat.size > 0) {
          entries.add(_RecordingEntry(file: file, stat: stat));
        }
      } on FileSystemException catch (error) {
        CrashLog.record('recordings list stat', error);
      }
    }
    entries.sort((a, b) => b.stat.modified.compareTo(a.stat.modified));
    return entries;
  }

  void _refresh() => setState(() => _files = _loadFiles());

  void _toggleSelection(File file) {
    setState(() {
      if (!_selectedPaths.add(file.path)) _selectedPaths.remove(file.path);
      _selectionMode = _selectedPaths.isNotEmpty;
    });
  }

  void _selectAll(List<_RecordingEntry> files) {
    setState(() {
      if (_selectedPaths.length == files.length) {
        _selectedPaths.clear();
        _selectionMode = false;
      } else {
        _selectedPaths
          ..clear()
          ..addAll(files.map((entry) => entry.file.path));
        _selectionMode = true;
      }
    });
  }

  Future<void> _toggleSelectAll() async {
    try {
      _selectAll(await _files);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not select recordings: $error')),
        );
      }
    }
  }

  void _openSelection(File file) {
    if (_selectionMode) {
      _toggleSelection(file);
      return;
    }
    unawaited(_openRecording(file));
  }

  Future<void> _openRecording(File file) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RecordingPlayerPage(file: file)),
    );
    if (mounted) _refresh();
  }

  Future<void> _shareRecording(File file) async {
    await _shareRecordings([file]);
  }

  Future<void> _shareRecordings(List<File> files) async {
    if (files.isEmpty) return;
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: files
              .map((file) => XFile(file.path, mimeType: 'video/mp4'))
              .toList(growable: false),
          text: files.length == 1
              ? 'CSN.Live recording'
              : '${files.length} CSN.Live recordings',
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not share this video: $error')),
        );
      }
    }
  }

  Future<bool> _confirmDelete(int count) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(count == 1 ? 'Delete this video?' : 'Delete videos?'),
          content: Text(
            'This removes ${count == 1 ? 'the video' : 'these $count videos'} '
            'and its app-only recording files from CSN.Live. Copies already '
            'saved to your phone gallery remain there.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton.tonal(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _deleteRecordings(List<File> files) async {
    if (files.isEmpty || !await _confirmDelete(files.length)) return;
    final docs = await getApplicationDocumentsDirectory();
    final recordingRoot = Directory(
      '${docs.path}${Platform.pathSeparator}recordings',
    ).absolute.path;
    var deleted = 0;
    var failed = 0;
    for (final file in files) {
      final session = file.parent;
      final isExpectedSession =
          session.parent.absolute.path == recordingRoot &&
          session.path.split(Platform.pathSeparator).last.startsWith('session_') &&
          file.uri.pathSegments.last.startsWith('CSNLive_');
      if (!isExpectedSession) {
        failed++;
        continue;
      }
      try {
        if (await session.exists()) await session.delete(recursive: true);
        deleted++;
      } catch (error) {
        failed++;
        CrashLog.record('delete recording', error);
      }
    }
    if (!mounted) return;
    setState(() {
      _selectionMode = false;
      _selectedPaths.clear();
      _files = _loadFiles();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failed == 0
              ? 'Deleted ${deleted == 1 ? 'video' : '$deleted videos'} from CSN.Live.'
              : 'Deleted $deleted; could not delete $failed.',
        ),
      ),
    );
  }

  Future<void> _handleMenu(String action, File file) async {
    switch (action) {
      case 'play':
        await _openRecording(file);
        return;
      case 'share':
        await _shareRecording(file);
        return;
      case 'gallery':
        await _saveRecordingToGallery(file);
        return;
      case 'delete':
        await _deleteRecordings([file]);
        return;
    }
  }

  Future<void> _saveRecordingToGallery(File file) async {
    try {
      await Gal.putVideo(file.path, album: 'CSN.Live');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Video saved to Pictures/CSN.Live.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save this video to the gallery: $error'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: _selectionMode
          ? IconButton(
              tooltip: 'Cancel selection',
              onPressed: () => setState(() {
                _selectionMode = false;
                _selectedPaths.clear();
              }),
              icon: const Icon(Icons.close),
            )
          : null,
      title: Text(
        _selectionMode ? '${_selectedPaths.length} selected' : 'Recordings',
      ),
      actions: [
        if (_selectionMode)
          IconButton(
            tooltip: 'Select all or clear selection',
            onPressed: _toggleSelectAll,
            icon: const Icon(Icons.select_all_rounded),
          ),
        if (!_selectionMode)
          IconButton(
            tooltip: 'Select videos',
            onPressed: () => setState(() => _selectionMode = true),
            icon: const Icon(Icons.checklist_rounded),
          ),
        IconButton(
          tooltip: 'Refresh recordings',
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<List<_RecordingEntry>>(
      future: _files,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFFE32636)),
          );
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load saved recordings.'),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  ),
                ],
              ),
            ),
          );
        }
        final files = snapshot.data ?? const <_RecordingEntry>[];
        if (files.isEmpty) {
          return const Center(
            child: Text(
              'Your saved camera + overlay videos will appear here.',
              textAlign: TextAlign.center,
            ),
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: .84,
          ),
          itemCount: files.length,
          itemBuilder: (context, index) {
            final entry = files[index];
            final file = entry.file;
            final stat = entry.stat;
            final selected = _selectedPaths.contains(file.path);
            return Card(
              clipBehavior: Clip.antiAlias,
              margin: EdgeInsets.zero,
              child: InkWell(
                onTap: () => _openSelection(file),
                onLongPress: () => _toggleSelection(file),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ColoredBox(color: Color(0xFF171719)),
                          Center(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: const Color(0xFFE32636).withValues(alpha: .9),
                                shape: BoxShape.circle,
                              ),
                              child: const Padding(
                                padding: EdgeInsets.all(12),
                                child: Icon(
                                  Icons.play_arrow_rounded,
                                  size: 34,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          if (selected)
                            const ColoredBox(
                              color: Color(0x55200000),
                              child: Center(
                                child: Icon(
                                  Icons.check_circle_rounded,
                                  size: 48,
                                  color: Color(0xFFE32636),
                                ),
                              ),
                            ),
                          Positioned(
                            top: 2,
                            right: 2,
                            child: PopupMenuButton<String>(
                              tooltip: 'Video options',
                              onSelected: (action) =>
                                  unawaited(_handleMenu(action, file)),
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                  value: 'play',
                                  child: ListTile(
                                    leading: Icon(Icons.play_arrow_rounded),
                                    title: Text('Play'),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'share',
                                  child: ListTile(
                                    leading: Icon(Icons.share_outlined),
                                    title: Text('Share'),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'gallery',
                                  child: ListTile(
                                    leading: Icon(Icons.save_alt_rounded),
                                    title: Text('Save to gallery'),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: ListTile(
                                    leading: Icon(Icons.delete_outline),
                                    title: Text('Delete from CSN.Live'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_selectionMode)
                            Positioned(
                              top: 3,
                              left: 3,
                              child: Icon(
                                selected
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked,
                                color: selected ? Colors.redAccent : Colors.white,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            file.uri.pathSegments.last,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${stat.modified.toLocal()} · ${(stat.size / 1048576).toStringAsFixed(1)} MB',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ),
    bottomNavigationBar: _selectionMode && _selectedPaths.isNotEmpty
        ? SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _shareRecordings(_selectedFiles),
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Share'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () => _deleteRecordings(_selectedFiles),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
                    ),
                  ),
                ],
              ),
            ),
          )
        : null,
  );
}

class RecordingPlayerPage extends StatefulWidget {
  const RecordingPlayerPage({super.key, required this.file});
  final File file;
  @override
  State<RecordingPlayerPage> createState() => _RecordingPlayerPageState();
}

class _RecordingPlayerPageState extends State<RecordingPlayerPage> {
  late final VideoPlayerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(widget.file)
      ..initialize().then((_) {
        if (mounted) setState(() {});
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Saved recording')),
    body: Center(
      child: _controller.value.isInitialized
          ? AspectRatio(
              aspectRatio: _controller.value.aspectRatio,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  VideoPlayer(_controller),
                  IconButton.filled(
                    onPressed: () => setState(
                      () => _controller.value.isPlaying
                          ? _controller.pause()
                          : _controller.play(),
                    ),
                    icon: Icon(
                      _controller.value.isPlaying
                          ? Icons.pause
                          : Icons.play_arrow,
                    ),
                  ),
                ],
              ),
            )
          : const CircularProgressIndicator(color: Color(0xFFE32636)),
    ),
  );
}

class RtspPlayerView extends StatefulWidget {
  const RtspPlayerView({
    super.key,
    required this.address,
    required this.onEvent,
  });
  final String address;
  final ValueChanged<Map<dynamic, dynamic>> onEvent;
  @override
  State<RtspPlayerView> createState() => RtspPlayerViewState();
}

class RtspPlayerViewState extends State<RtspPlayerView> {
  MethodChannel? _methods;
  StreamSubscription<dynamic>? _events;
  Timer? _fallbackTimer;
  Completer<void>? _recordingStopped;
  Future<String?>? _stopRecordingInFlight;
  int _attempt = 0;
  int _connectGeneration = 0;
  DateTime? _lastBufferingTrace;
  bool _hasVideoOutput = false, _recording = false;

  void _onCreated(int id) {
    _methods = MethodChannel('csn_live/player/$id');
    _events = EventChannel('csn_live/events/$id')
        .receiveBroadcastStream()
        .listen(
          _handleEvent,
          onError: (Object error) =>
              widget.onEvent({'type': 'error', 'message': '$error'}),
        );
    unawaited(_connect(forceTcp: false));
  }

  Future<void> _connect({
    required bool forceTcp,
    bool hardwareDecoder = true,
  }) async {
    _fallbackTimer?.cancel();
    final generation = ++_connectGeneration;
    _attempt = forceTcp ? (hardwareDecoder ? 1 : 2) : 0;
    _hasVideoOutput = false;
    CrashLog.trace(
      'player: connect attempt ${_attempt + 1} '
      '(transport=${forceTcp ? 'tcp' : 'auto'}, decoder=${hardwareDecoder ? 'hardware' : 'software'})',
    );
    try {
      await _methods?.invokeMethod<bool>('connect', {
        'url': widget.address,
        'forceTcp': forceTcp,
        'hardwareDecoder': hardwareDecoder,
      });
    } on PlatformException catch (error) {
      _advanceOrReport(error.message ?? error.code);
      return;
    } catch (error) {
      _advanceOrReport('$error');
      return;
    }
    if (mounted && generation == _connectGeneration && !_hasVideoOutput) {
      _fallbackTimer = Timer(const Duration(seconds: 9), () {
        if (mounted && generation == _connectGeneration && !_hasVideoOutput) {
          _advanceOrReport(
            'No video output after ${_attempt == 0 ? 'automatic transport' : (_attempt == 1 ? 'RTSP/TCP' : 'software decode')}.',
          );
        }
      });
    }
  }

  void _advanceOrReport(String details) {
    if (!mounted) return;
    _fallbackTimer?.cancel();
    if (_attempt < 2) {
      final nextHardwareDecoder = _attempt == 0;
      CrashLog.trace(
        'player: $details Retrying with '
        '${nextHardwareDecoder ? 'RTSP/TCP' : 'software decoding over RTSP/TCP'}.',
      );
      unawaited(_connect(forceTcp: true, hardwareDecoder: nextHardwareDecoder));
      return;
    }
    widget.onEvent({
      'type': 'error',
      'message':
          'LibVLC started the stream but did not produce a video picture. Check that this camera QR points to a video stream, the camera is sending H.264/H.265 video, and the phone is on club Wi-Fi. Try again after checking the camera.',
      'details': details,
    });
  }

  void _handleEvent(dynamic value) {
    if (value is! Map) return;
    final event = Map<dynamic, dynamic>.from(value);
    final eventType = event['type'];
    final width = (event['width'] as num?)?.toInt() ?? 0;
    final height = (event['height'] as num?)?.toInt() ?? 0;
    final now = DateTime.now();
    final shouldTraceBuffering =
        eventType != 'buffering' ||
        _lastBufferingTrace == null ||
        now.difference(_lastBufferingTrace!) >= const Duration(seconds: 5);
    if (eventType != 'buffering' || shouldTraceBuffering) {
      if (eventType == 'buffering') _lastBufferingTrace = now;
      CrashLog.trace(
        'player: $eventType${width > 0 || height > 0 ? ' ${width}x$height' : ''}'
        '${event['videoTrack'] == null ? '' : ' videoTrack=${event['videoTrack']}'}'
        '${event['videoTracks'] == null ? '' : ' videoTracks=${event['videoTracks']}'}'
        '${event['outputs'] == null ? '' : ' outputs=${event['outputs']}'}'
        '${event['transport'] == null ? '' : ' transport=${event['transport']}'}'
        '${event['hardwareDecoder'] == null ? '' : ' hardwareDecoder=${event['hardwareDecoder']}'}',
      );
    }
    if (Platform.isIOS && eventType == 'playing' && width > 0 && height > 0) {
      event['type'] = 'videoOutput';
    }
    // LibVLC can display live RTSP frames while its current video track still
    // reports no width/height. A pending dimensions event is emitted only after
    // LibVLC reports a positive Vout count, which is enough to mark the picture
    // live and allow native-stream recording. Keep the default aspect ratio
    // until track dimensions become available.
    if (eventType == 'videoOutputPending') {
      event['type'] = 'videoOutput';
      event['dimensionsPending'] = true;
    }
    if (eventType == 'videoOutput' ||
        eventType == 'videoOutputPending' ||
        event['type'] == 'videoOutput') {
      _hasVideoOutput = true;
      _connectGeneration++;
      _fallbackTimer?.cancel();
    }
    if (event['type'] == 'recording') {
      _recording = event['active'] == true;
      final stopped = _recordingStopped;
      if (!_recording && stopped != null) {
        if (!stopped.isCompleted) stopped.complete();
      }
    }
    if (event['type'] == 'error' &&
        !_hasVideoOutput &&
        _attempt < 2 &&
        mounted) {
      _advanceOrReport(
        event['message'] as String? ?? 'LibVLC could not open the stream.',
      );
      return;
    }
    widget.onEvent(event);
  }

  Future<bool> startRecording(String directory) async {
    final result =
        await _methods?.invokeMethod<bool>('startRecording', {
          'directory': directory,
        }) ??
        false;
    _recording = result;
    return result;
  }

  Future<String?> stopRecording() async {
    final activeStop = _stopRecordingInFlight;
    if (activeStop != null) return activeStop;

    final stopped = _recording ? Completer<void>() : null;
    _recordingStopped = stopped;
    final operation = _stopRecordingAndWait(stopped);
    _stopRecordingInFlight = operation;
    try {
      return await operation;
    } finally {
      if (identical(_stopRecordingInFlight, operation)) {
        _stopRecordingInFlight = null;
      }
      if (identical(_recordingStopped, stopped)) _recordingStopped = null;
      _recording = false;
    }
  }

  Future<String?> _stopRecordingAndWait(Completer<void>? stopped) async {
    final result = await _methods?.invokeMethod<String>('stopRecording');
    // Native video containers may still be flushing to disk after the stop
    // request returns. Wait for LibVLC's stopped event before FFmpeg reads it.
    if (stopped != null) {
      await stopped.future.timeout(
        const Duration(seconds: 8),
        onTimeout: () {},
      );
    }
    return result;
  }

  Future<void> setMuted(bool muted) =>
      _methods?.invokeMethod<void>('mute', {'muted': muted}) ?? Future.value();
  Future<void> disconnect() async {
    _fallbackTimer?.cancel();
    await _methods?.invokeMethod<void>('disconnect');
  }

  Future<void> reconnect() => _connect(forceTcp: false);

  @override
  void dispose() {
    _fallbackTimer?.cancel();
    unawaited(_events?.cancel());
    if (_recording) {
      unawaited(stopRecording());
    }
    unawaited(_methods?.invokeMethod<void>('disconnect'));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const viewType = 'csn_live/native_player';
    if (Platform.isAndroid) {
      return AndroidView(
        viewType: viewType,
        onPlatformViewCreated: _onCreated,
        creationParamsCodec: const StandardMessageCodec(),
      );
    }
    if (Platform.isIOS) {
      return UiKitView(
        viewType: viewType,
        onPlatformViewCreated: _onCreated,
        creationParamsCodec: const StandardMessageCodec(),
      );
    }
    return const ColoredBox(
      color: Colors.black,
      child: Center(child: Text('CSN.Live supports Android and iOS.')),
    );
  }
}

class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});
  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage>
    with WidgetsBindingObserver {
  static const _wifiHelp =
      'Connect the phone to the same Wi-Fi as the camera and try again. If it still does not work, contact CSN.Live support.';
  late final MobileScannerController _controller;
  bool _handled = false;
  bool _analyzingImage = false;
  bool _loggedCameraError = false;
  DateTime? _lastWrongQr;
  String? _notice;
  Future<void> _cameraOperation = Future<void>.value();

  @override
  void initState() {
    super.initState();
    CrashLog.trace('scanner: page opened');
    _controller = MobileScannerController(
      autoStart: false,
      formats: const [BarcodeFormat.qrCode],
      detectionSpeed: DetectionSpeed.noDuplicates,
    );
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_startCamera());
    });
  }

  Future<void> _queueCameraOperation(Future<void> Function() action) {
    final result = _cameraOperation.then((_) => action());
    // Keep the queue usable after an operation reports an error.
    _cameraOperation = result.catchError((Object _) {});
    return result;
  }

  Future<void> _startCamera() => _queueCameraOperation(() async {
    if (_handled ||
        _controller.value.isRunning ||
        _controller.value.isStarting) {
      return;
    }
    try {
      CrashLog.trace('scanner: camera start requested');
      await _controller.start();
      CrashLog.trace('scanner: camera started');
      if (mounted && _notice != null) setState(() => _notice = null);
    } catch (error, stack) {
      CrashLog.record('scanner start', error, stack);
      if (mounted) {
        setState(
          () => _notice =
              'The phone camera did not open. Allow Camera access for CSN.Live in the phone Settings, then tap Try again. $_wifiHelp',
        );
      }
    }
  });

  Future<void> _stopCamera() => _queueCameraOperation(() async {
    if (!_controller.value.isRunning && !_controller.value.isStarting) return;
    try {
      // Do not time out native shutdown: disposing before CameraX finishes
      // stopping can crash the Android process without a Dart error.
      await _controller.stop();
    } catch (error, stack) {
      CrashLog.record('scanner stop', error, stack);
      rethrow;
    }
  });

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_handled || _analyzingImage || !_controller.value.hasCameraPermission) {
      return;
    }
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_startCamera());
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        unawaited(_stopCamera());
      case AppLifecycleState.detached:
        break;
    }
  }

  void _showWrongQr() {
    final now = DateTime.now();
    if (_lastWrongQr != null &&
        now.difference(_lastWrongQr!) < const Duration(seconds: 2)) {
      return;
    }
    _lastWrongQr = now;
    CrashLog.trace('scanner: QR is not a CSN.Live camera label');
    if (!mounted) return;
    // Keep the page open and show a fixed help note in place of a snackbar.
    setState(
      () => _notice =
          'This QR is not a CSN.Live camera label. Use the label printed for your camera. $_wifiHelp',
    );
  }

  Future<void> _pickQrImage() async {
    if (_handled || _analyzingImage) return;
    _analyzingImage = true;
    setState(() {});
    CrashLog.trace('scanner: QR image picker opened');
    try {
      await _stopCamera();
      final image = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (!mounted) return;
      if (image == null) {
        unawaited(_startCamera());
        return;
      }

      CrashLog.trace('scanner: analyzing QR image');
      final capture = await _controller.analyzeImage(
        image.path,
        formats: const [BarcodeFormat.qrCode],
      );
      if (!mounted) return;
      if (capture == null || capture.barcodes.isEmpty) {
        _showWrongQr();
        unawaited(_startCamera());
        return;
      }
      _onDetect(capture);
      if (!_handled) unawaited(_startCamera());
    } catch (error, stack) {
      CrashLog.record('scanner image', error, stack);
      if (mounted) {
        setState(
          () => _notice =
              'Could not read a QR code from that image. Choose a clear image of the camera label and try again.',
        );
        unawaited(_startCamera());
      }
    } finally {
      _analyzingImage = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _open(CameraConfig config) async {
    // Keep this stopped scanner route alive underneath the stream. CameraX
    // and LibVLC then do not start or dispose their native surfaces together.
    CrashLog.trace('scanner: camera label read (${config.name})');
    try {
      await _stopCamera();
    } catch (_) {
      if (!mounted) return;
      _handled = false;
      setState(
        () => _notice =
            'The camera could not close safely. Tap Try again, then scan the label once more.',
      );
      return;
    }
    if (!mounted) return;
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => CameraPage(config: config)),
      );
    } catch (error, stack) {
      CrashLog.record('open camera feed', error, stack);
      if (mounted) {
        setState(
          () => _notice =
              'The camera screen could not open. Try scanning the label again.',
        );
      }
    } finally {
      if (mounted) {
        _handled = false;
        unawaited(_startCamera());
      }
    }
  }

  Future<void> _cancelScan() async {
    if (_handled) return;
    _handled = true;
    try {
      await _stopCamera();
    } catch (error, stack) {
      CrashLog.record('scanner cancel', error, stack);
      if (mounted) {
        _handled = false;
        setState(
          () => _notice =
              'The scanner could not close safely. Tap Back again to retry.',
        );
      }
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled || !mounted) return;
    CameraConfig? config;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value == null || value.isEmpty) continue;
      config = CameraConfig.decodeQr(value);
      if (config != null) break;
    }
    if (config == null) {
      _showWrongQr();
      return;
    }
    _handled = true;
    unawaited(_open(config));
  }

  @override
  void dispose() {
    CrashLog.trace('scanner: page closed');
    WidgetsBinding.instance.removeObserver(this);
    unawaited(
      _queueCameraOperation(() async {
        if (_controller.value.isRunning || _controller.value.isStarting) {
          await _controller.stop();
        }
        await _controller.dispose();
      }),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Cancel scanning',
        onPressed: _cancelScan,
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      title: const Text('Scan camera QR'),
    ),
    body: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF171717),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.wifi_rounded, color: Color(0xFFFFB8B8)),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Connect to the club Wi-Fi only, then scan the camera label.',
                    style: TextStyle(color: Colors.white, height: 1.3),
                  ),
                ),
              ],
            ),
          ),
          if (_notice != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF2B1113),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: Color(0xFFFFB8B8),
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _notice!,
                      style: const TextStyle(
                        color: Color(0xFFFFB8B8),
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: MobileScanner(
                controller: _controller,
                useAppLifecycleState: false,
                onDetect: _onDetect,
                errorBuilder: (context, error) {
                  if (!_loggedCameraError) {
                    _loggedCameraError = true;
                    CrashLog.record('scanner camera', error);
                  }
                  return ColoredBox(
                    color: Colors.black,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.no_photography_outlined,
                              color: Colors.white70,
                              size: 42,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'The camera could not open. Allow Camera access for CSN.Live in the phone Settings, then tap Try again. $_wifiHelp',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white70),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton(
                                  onPressed: () {
                                    CrashLog.trace('scanner: Try again tapped');
                                    setState(() => _notice = null);
                                    unawaited(_startCamera());
                                  },
                                  child: const Text('Try again'),
                                ),
                                TextButton(
                                  onPressed: () => unawaited(CrashLog.share()),
                                  child: const Text('Send app log'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _analyzingImage ? null : _pickQrImage,
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(
              _analyzingImage ? 'Reading QR image…' : 'Upload QR image',
            ),
          ),
        ],
      ),
    ),
  );
}

class CameraSetupPage extends StatefulWidget {
  const CameraSetupPage({super.key});
  @override
  State<CameraSetupPage> createState() => _CameraSetupPageState();
}

class _CameraSetupPageState extends State<CameraSetupPage> {
  final _name = TextEditingController(),
      _address = TextEditingController(),
      _overlay = TextEditingController();
  final _qrKey = GlobalKey();
  String? _qrValue, _error;
  bool _watermark = true;
  @override
  void initState() {
    super.initState();
    _overlay.text =
        'https://csnlive.ai.studio/scorebug/comp-yuvrock-707/1/broadcast-bar?pos=bottom-center&clock=1&meta=1';
  }

  void _generate() {
    if (_name.text.trim().isEmpty || !isStreamAddress(_address.text)) {
      setState(
        () => _error =
            'Enter a camera name and a full link (rtsp, rtmp, or http/https).',
      );
      return;
    }
    final overlayText = _overlay.text.trim();
    final overlayUri = overlayText.isEmpty ? null : Uri.tryParse(overlayText);
    if (overlayText.isNotEmpty &&
        (overlayUri == null ||
            overlayUri.host.isEmpty ||
            !const {
              'http',
              'https',
            }.contains(overlayUri.scheme.toLowerCase()))) {
      setState(
        () => _error =
            'The OBS browser overlay must be a complete http:// or https:// link.',
      );
      return;
    }
    setState(() {
      _qrValue = CameraConfig(
        name: _name.text.trim(),
        rtspUrl: _address.text.trim(),
        overlayUrl: overlayText,
        watermarkEnabled: _watermark,
      ).encodeQr();
      _error = null;
    });
  }

  Future<void> _shareQr() async {
    try {
      final boundary =
          _qrKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not render QR image.');
      final bytes = data.buffer.asUint8List();
      final name =
          '${_name.text.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}_camera_qr.png';
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, name: name, mimeType: 'image/png')],
          fileNameOverrides: [name],
          text: 'CSN.Live camera label: ${_name.text.trim()}',
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not share QR image: $error')),
        );
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _overlay.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Camera setup')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Create a camera label',
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'Enter the link that plays in VLC. Generate the QR, then share or print the image and place it next to the camera.',
          style: TextStyle(color: Color(0xFFAAAAAA), height: 1.45),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _name,
          decoration: const InputDecoration(
            labelText: 'Camera name',
            hintText: 'Front entrance',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _address,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Camera stream link',
            hintText: 'rtsp://camera-ip:554/stream',
            helperText: 'RTSP, RTMP, and HLS links work.',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _overlay,
          keyboardType: TextInputType.url,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'OBS browser overlay URL',
            hintText: 'https://your-overlay-page…',
            prefixIcon: Icon(Icons.layers_outlined),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: const Color(0xFF2B1113),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            'The QR contains the camera address and overlay URL. Anyone who can scan or copy it can read both. Use a dedicated camera login and place the label where only intended users can reach it.',
            style: TextStyle(
              color: Color(0xFFFFB8B8),
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: _watermark,
          title: const Text('CSN.Live logo on recordings'),
          subtitle: const Text('Adds the brand mark to the top-right.'),
          activeTrackColor: const Color(0xFFE32636),
          onChanged: (value) => setState(() {
            _watermark = value;
            _qrValue = null;
          }),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              _error!,
              style: const TextStyle(color: Color(0xFFFF7777)),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _generate,
          icon: const Icon(Icons.qr_code_2),
          label: const Text('Generate QR'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFE32636),
          ),
        ),
        if (_qrValue != null) ...[
          const SizedBox(height: 24),
          RepaintBoundary(
            key: _qrKey,
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  QrImageView(
                    data: _qrValue!,
                    size: 240,
                    backgroundColor: Colors.white,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _name.text.trim(),
                    style: const TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const Text(
                    'Scan with CSN.Live',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _shareQr,
            icon: const Icon(Icons.ios_share),
            label: const Text('Share or print QR image'),
          ),
        ],
      ],
    ),
  );
}

class _BrandTitle extends StatelessWidget {
  const _BrandTitle();
  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'CSN.Live',
        style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2),
      ),
      Text(
        'CAMERA + OBS OVERLAY',
        style: TextStyle(
          fontSize: 10,
          color: Color(0xFF929292),
          letterSpacing: 1.1,
        ),
      ),
    ],
  );
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge({
    required this.live,
    required this.recording,
    this.failed = false,
  });
  final bool live, recording, failed;
  @override
  Widget build(BuildContext context) {
    final color = recording
        ? const Color(0xFFFF3344)
        : (live
              ? const Color(0xFF51D18C)
              : (failed ? const Color(0xFFFF6B6B) : const Color(0xFFFFB454)));
    final label = recording
        ? 'REC'
        : (live ? 'LIVE' : (failed ? 'OFFLINE' : 'CONNECTING'));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .75),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: .8,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPanel extends StatelessWidget {
  const _InfoPanel({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 17, color: const Color(0xFF888888)),
      const SizedBox(width: 9),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            color: Color(0xFF888888),
            fontSize: 12,
            height: 1.4,
          ),
        ),
      ),
    ],
  );
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, this.onRetry});
  final String message;
  final Future<void> Function()? onRetry;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: const Color(0xFF2B1113),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          message,
          style: const TextStyle(
            color: Color(0xFFFFB8B8),
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Connect the phone to the same Wi-Fi as the camera, then try again. If it still does not work, contact CSN.Live support.',
          style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (onRetry != null)
              OutlinedButton.icon(
                onPressed: () => unawaited(onRetry!()),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Try again'),
              ),
            TextButton.icon(
              onPressed: () => unawaited(CrashLog.share()),
              icon: const Icon(Icons.bug_report_outlined, size: 18),
              label: const Text('Send app log'),
            ),
          ],
        ),
      ],
    ),
  );
}
