import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';

/// Zero-dependency private on-device JSON persistence.
/// On Android, writes to Context.filesDir/todo_ai_state.json via MethodChannel.
/// During widget/unit tests, silently no-ops so tests stay isolated.
class LocalStore {
  static const MethodChannel _channel = MethodChannel('com.todoai.app/storage');
  static const String _fileName = 'todo_ai_state.json';

  Future<File?> _resolveFile() async {
    try {
      final dirPath = await _channel.invokeMethod<String>('getFilesDir');
      if (dirPath == null || dirPath.isEmpty) return null;
      return File('$dirPath/$_fileName');
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> read() async {
    try {
      final file = await _resolveFile();
      if (file == null || !await file.exists()) return null;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(Map<String, dynamic> data) async {
    try {
      final file = await _resolveFile();
      if (file == null) return;
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(data), flush: true);
      await tmp.rename(file.path);
    } catch (_) {
      // Ignore storage write errors gracefully to avoid crashing UX
    }
  }

  Future<void> clear() async {
    try {
      final file = await _resolveFile();
      if (file != null && await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}
