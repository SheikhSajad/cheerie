import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../app/theme.dart';
import '../core/plan.dart';
import '../features/member/member_controller.dart' show audioUrl;
import 'common.dart';

/// Replays a finished draw from its recorded timeline, in sync with the
/// organiser's recorded audio when there is one.
class ReplayScreen extends StatefulWidget {
  const ReplayScreen({super.key, required this.plan, required this.draw, required this.pool});
  final Plan plan;
  final Map<String, dynamic> draw;
  final List<String> pool;
  @override
  State<ReplayScreen> createState() => _S();
}

class _S extends State<ReplayScreen> {
  AudioPlayer? _player;
  final _watch = Stopwatch();
  Timer? _tick;
  int _offsetMs = 0;
  bool _playing = false;
  String? _audioErr;

  int get _t => _player != null ? _player!.position.inMilliseconds : _offsetMs + _watch.elapsedMilliseconds;

  @override
  void initState() {
    super.initState();
    final path = widget.draw['audio_path'] as String?;
    if (path != null) {
      _player = AudioPlayer();
      _player!.setUrl(audioUrl(path)).catchError((e) {
        if (mounted) setState(() => _audioErr = "The audio couldn't be loaded — playing the draw without sound.");
        _player?.dispose();
        _player = null;
        return null;
      });
      _player!.playerStateStream.listen((st) {
        if (st.processingState == ProcessingState.completed && mounted) setState(() => _playing = false);
      });
    }
    _tick = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted) return;
      final end = ReplayFrame.at(widget.draw, 0).endMs;
      if (_player == null && _playing && _t >= end) {
        _watch.stop();
        _playing = false;
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      _player?.pause();
      _watch.stop();
      setState(() => _playing = false);
      return;
    }
    final end = ReplayFrame.at(widget.draw, 0).endMs;
    if (_t >= end) await _restart();
    setState(() => _playing = true);
    if (_player != null) {
      _player!.play();
    } else {
      _watch.start();
    }
  }

  Future<void> _restart() async {
    await _player?.seek(Duration.zero);
    _watch
      ..stop()
      ..reset();
    _offsetMs = 0;
  }

  @override
  Widget build(BuildContext context) {
    final k = (widget.draw['k'] as num).toInt();
    final f = ReplayFrame.at(widget.draw, _t);
    final last = f.revealed.isEmpty ? null : f.revealed.last;
    final dur = _player?.duration?.inMilliseconds ?? f.endMs;
    final progress = dur <= 0 ? 0.0 : (_t / dur).clamp(0.0, 1.0);
    return Scaffold(
      appBar: AppBar(title: Text('Replay · Draw ${k + 1}')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        HeroCard(
          child: Column(children: [
            Text('${widget.plan.name} · ${f.revealed.length}/${(widget.draw['winners'] as List?)?.length ?? 0} winners',
                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            Drum(pool: widget.pool, spinning: f.spinning, winner: last?['name'] as String?),
            const SizedBox(height: 16),
            LinearProgressIndicator(value: progress, color: C.sun, backgroundColor: Colors.white24, minHeight: 6, borderRadius: BorderRadius.circular(3)),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: C.violet),
                iconSize: 36,
                onPressed: _toggle,
                icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
              ),
              const SizedBox(width: 12),
              IconButton(
                color: Colors.white,
                onPressed: () async {
                  await _restart();
                  setState(() {});
                },
                icon: const Icon(Icons.replay_rounded),
              ),
            ]),
          ]),
        ),
        if (_audioErr != null) Padding(padding: const EdgeInsets.all(12), child: Text(_audioErr!, style: const TextStyle(color: C.muted))),
        if (widget.draw['audio_path'] == null)
          const Padding(padding: EdgeInsets.all(12), child: Text('No audio was recorded for this draw.', style: TextStyle(color: C.muted))),
        if (f.revealed.isNotEmpty) const Section('Winners'),
        ...f.revealed.map((w) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(child: ListTile(leading: Avatar('${w['name']}', winner: true), title: Text('${w['name']}', style: const TextStyle(fontWeight: FontWeight.w700)))),
            )),
      ]),
    );
  }
}
