import 'dart:convert';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Records the organiser's voice during a live draw so members who missed it
/// can replay it. Failure here never blocks the draw itself.
class DrawRecorder {
  final _r = AudioRecorder();
  bool active = false;

  String get mime => kIsWeb ? 'audio/webm' : 'audio/mp4';

  Future<bool> start() async {
    try {
      if (!await _r.hasPermission()) return false;
      if (kIsWeb) {
        await _r.start(const RecordConfig(encoder: AudioEncoder.opus), path: '');
      } else {
        final dir = await getTemporaryDirectory();
        await _r.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, numChannels: 1),
            path: '${dir.path}/draw-${DateTime.now().millisecondsSinceEpoch}.m4a');
      }
      active = true;
      return true;
    } catch (e) {
      debugPrint('record $e');
      return false;
    }
  }

  /// Stops and returns the recording as a data URL (what the server expects), or null.
  Future<String?> stop() async {
    if (!active) return null;
    active = false;
    try {
      final path = await _r.stop();
      if (path == null || path.isEmpty) return null;
      final bytes = await XFile(path).readAsBytes();
      if (bytes.isEmpty) return null;
      return 'data:$mime;base64,${base64Encode(bytes)}';
    } catch (e) {
      debugPrint('record stop $e');
      return null;
    }
  }

  Future<void> dispose() async {
    try {
      if (active) await _r.stop();
    } catch (_) {}
    await _r.dispose();
  }
}
