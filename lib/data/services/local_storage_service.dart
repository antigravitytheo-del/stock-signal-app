import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Zero-dependency local JSON file persistence service.
/// Uses Android `MainActivity` MethodChannel (`filesDir`) on device,
/// and falls back cleanly to system temp directory in headless/unit tests.
class LocalStorageService {
  LocalStorageService({
    String? overrideDirectoryPath,
    this.fileName = 'stock_signal_state.json',
  }) : _overrideDirectoryPath = overrideDirectoryPath;

  static const MethodChannel _channel =
      MethodChannel('com.stocksignal.app/storage');

  final String? _overrideDirectoryPath;
  final String fileName;
  String? _resolvedDir;

  Future<String> _getDirectoryPath() async {
    final overridePath = _overrideDirectoryPath;
    if (overridePath != null) return overridePath;
    if (_resolvedDir != null) return _resolvedDir!;
    try {
      final path = await _channel.invokeMethod<String>('getFilesDir');
      if (path != null && path.isNotEmpty) {
        _resolvedDir = path;
        return path;
      }
    } catch (_) {
      // Fallback when running outside Android platform channel (tests / CLI).
    }
    _resolvedDir = Directory.systemTemp.path;
    return _resolvedDir!;
  }

  Future<Map<String, dynamic>?> readJson() async {
    try {
      final dir = await _getDirectoryPath();
      final file = File('$dir${Platform.pathSeparator}$fileName');
      if (!await file.exists()) return null;
      final content = await file.readAsString();
      if (content.trim().isEmpty) return null;
      final decoded = jsonDecode(content);
      if (decoded is Map<String, dynamic>) return decoded;
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> writeJson(Map<String, dynamic> data) async {
    try {
      final dir = await _getDirectoryPath();
      final directory = Directory(dir);
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
      final file = File('$dir${Platform.pathSeparator}$fileName');
      await file.writeAsString(jsonEncode(data), flush: true);
    } catch (_) {
      // Non-fatal: keep in-memory state responsive even if storage is read-only.
    }
  }
}
