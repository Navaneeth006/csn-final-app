import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Writes app errors and key steps to a small text file on the phone so the
/// user can send it to support.
///
/// Dart and Flutter errors are caught here. A native camera crash kills the
/// whole app before Dart runs, but the last trace lines stay in the file.
class CrashLog {
  CrashLog._();

  static const _fileName = 'csn_live_crash_log.txt';
  static const _maxBytes = 64 * 1024;
  static const _maxShareChars = 12000;
  static File? _file;

  /// Call once in `main()` before `runApp`.
  static Future<void> init() async {
    try {
      final dir = await getApplicationSupportDirectory();
      _file = File('${dir.path}${Platform.pathSeparator}$_fileName');
    } catch (_) {
      _file = null;
    }
    FlutterError.onError = (details) {
      record('flutter', details.exception, details.stack);
      FlutterError.presentError(details);
    };
    ui.PlatformDispatcher.instance.onError = (error, stack) {
      record('async', error, stack);
      return true;
    };
    trace('app started (${Platform.operatingSystem})');
  }

  /// Write a short step line, for example "scanner: page opened".
  static void trace(String message) => _append(message);

  /// Write an error with its stack trace.
  static void record(String tag, Object error, [StackTrace? stack]) {
    final text = StringBuffer('$tag error: $error');
    if (stack != null) {
      final lines = stack.toString().split('\n').take(18).join('\n');
      text.write('\n$lines');
    }
    _append(text.toString());
  }

  static void _append(String body) {
    final file = _file;
    if (file == null) return;
    try {
      if (file.existsSync() && file.lengthSync() > _maxBytes) {
        final old = file.readAsStringSync();
        final keep = old.substring(old.length - _maxBytes ~/ 2);
        final cut = keep.indexOf('\n');
        file.writeAsStringSync(cut >= 0 ? keep.substring(cut + 1) : keep);
      }
      final stamp = DateTime.now().toIso8601String();
      file.writeAsStringSync(
        '[$stamp] $body\n',
        mode: FileMode.append,
        flush: true,
      );
    } catch (_) {
      // Never let logging break the app.
    }
  }

  /// Read the log text. Returns an empty string when there is no log.
  static String read() {
    try {
      final file = _file;
      if (file != null && file.existsSync()) return file.readAsStringSync();
    } catch (_) {}
    return '';
  }

  /// Open the phone share sheet with the log text.
  static Future<void> share() async {
    final log = read().trim();
    final text = log.isEmpty
        ? 'No app error log was written on this phone.'
        : (log.length > _maxShareChars
              ? log.substring(log.length - _maxShareChars)
              : log);
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: 'CSN.Live app log'),
      );
    } catch (_) {}
  }
}
