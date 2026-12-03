
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';

File? _logFile;

File _log() {
  final f = _logFile;
  if (f != null) return f;
  try {
    final dir = File.fromUri(Platform.script).parent;
    _logFile = File('${dir.path}${Platform.pathSeparator}app_debug.log');
  } catch (_) {
    _logFile = File('app_debug.log');
  }
  return _logFile!;
}

void _trace(String message) {
  debugPrint(message);
  try {
    _log().writeAsStringSync(
      '${DateTime.now().toIso8601String()} $message\n',
      mode: FileMode.append,
      flush: true,
    );
  } catch (_) {}
}

void main() {
  _trace('=== app start ===');
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    _trace('FLUTTER_ERROR: ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    _trace('PLATFORM_ERROR: $error\n$stack');
    return true;
  };

  runApp(const ProviderScope(child: WhatEatingApp()));
}
