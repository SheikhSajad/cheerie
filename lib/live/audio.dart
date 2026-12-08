import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'channel.dart';

/// Live organiser audio over WebRTC: one peer connection from the organiser to
/// each listening member. Signalling messages match the web apps exactly, so
/// Flutter and browser clients can talk to each other.
const _ice = {
  'iceServers': [
    {
      'urls': ['stun:stun.l.google.com:19302', 'stun:stun1.l.google.com:19302', 'stun:stun.cloudflare.com:3478']
    }
  ]
};

Map<String, dynamic> _desc(RTCSessionDescription? d) => {'sdp': d?.sdp, 'type': d?.type};

RTCSessionDescription _toDesc(dynamic m) => RTCSessionDescription(m['sdp'] as String?, m['type'] as String?);

RTCIceCandidate _toIce(dynamic m) => RTCIceCandidate(m['candidate'] as String?, m['sdpMid'] as String?, (m['sdpMLineIndex'] as num?)?.toInt());

Map<String, dynamic> _ice2map(RTCIceCandidate c) => {'candidate': c.candidate, 'sdpMid': c.sdpMid, 'sdpMLineIndex': c.sdpMLineIndex};

/// Organiser side.
class Broadcaster {
  Broadcaster._(this.chan, this.stream);
  final LiveChannel chan;
  final MediaStream stream;
  final _peers = <String, RTCPeerConnection>{};
  final _connected = <String>{};
  VoidCallback? onListeners;

  static Future<Broadcaster> start(LiveChannel chan) async {
    final s = await navigator.mediaDevices.getUserMedia({'audio': {'echoCancellation': true, 'noiseSuppression': true}, 'video': false});
    return Broadcaster._(chan, s);
  }

  int get listeners => _connected.length;

  Future<void> _offerTo(String peer) async {
    await _drop(peer);
    final pc = await createPeerConnection(_ice);
    _peers[peer] = pc;
    for (final t in stream.getAudioTracks()) {
      await pc.addTrack(t, stream);
    }
    pc.onIceCandidate = (c) {
      if (c.candidate != null) chan.send('sig', {'t': 'ice', 'to': peer, 'c': _ice2map(c)});
    };
    pc.onConnectionState = (s) {
      if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        _connected.add(peer);
      } else {
        _connected.remove(peer);
      }
      if (s == RTCPeerConnectionState.RTCPeerConnectionStateFailed || s == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
        _drop(peer);
      }
      onListeners?.call();
    };
    final o = await pc.createOffer({'offerToReceiveAudio': false});
    await pc.setLocalDescription(o);
    chan.send('sig', {'t': 'offer', 'to': peer, 'sdp': _desc(await pc.getLocalDescription())});
  }

  Future<void> _drop(String peer) async {
    final pc = _peers.remove(peer);
    _connected.remove(peer);
    if (pc != null) {
      try {
        await pc.close();
      } catch (_) {}
    }
  }

  Future<void> handle(Map<String, dynamic> s) async {
    try {
      final t = s['t'];
      if (t == 'hello') {
        await _offerTo('${s['peer']}');
      } else if (t == 'answer' && _peers.containsKey(s['from'])) {
        await _peers[s['from']]!.setRemoteDescription(_toDesc(s['sdp']));
      } else if (t == 'ice-m' && _peers.containsKey(s['from'])) {
        await _peers[s['from']]!.addCandidate(_toIce(s['c']));
      }
    } catch (e) {
      debugPrint('rtc $e');
    }
  }

  void announce() => chan.send('sig', {'t': 'org-on'});

  void setMuted(bool muted) {
    for (final t in stream.getAudioTracks()) {
      t.enabled = !muted;
    }
  }

  Future<void> close() async {
    chan.send('sig', {'t': 'org-off'});
    for (final p in _peers.keys.toList()) {
      await _drop(p);
    }
    for (final t in stream.getTracks()) {
      await t.stop();
    }
    await stream.dispose();
  }
}

enum ListenState { off, connecting, waiting, live, failed }

/// Member side. Keep [renderer] in the widget tree (an RTCVideoView) so the
/// browser build has an element to play the audio through.
class Listener {
  Listener(this.chan, this.onState);
  final LiveChannel chan;
  final void Function(ListenState) onState;
  final peer = 'm${Random().nextInt(1 << 30).toRadixString(36)}';
  final renderer = RTCVideoRenderer();
  RTCPeerConnection? _pc;
  bool _on = false;
  bool _init = false;

  bool get on => _on;

  Future<void> start() async {
    if (!_init) {
      await renderer.initialize();
      _init = true;
    }
    _on = true;
    onState(ListenState.connecting);
    hello();
  }

  void hello() {
    if (_on) chan.send('sig', {'t': 'hello', 'peer': peer});
  }

  Future<void> _closePc() async {
    final pc = _pc;
    _pc = null;
    if (pc != null) {
      try {
        await pc.close();
      } catch (_) {}
    }
  }

  Future<void> stop() async {
    _on = false;
    await _closePc();
    renderer.srcObject = null;
    onState(ListenState.off);
  }

  Future<void> handle(Map<String, dynamic> s) async {
    if (!_on) return;
    try {
      final t = s['t'];
      if (t == 'org-on') {
        hello();
      } else if (t == 'org-off') {
        await _closePc();
        onState(ListenState.waiting);
      } else if (t == 'offer' && s['to'] == peer) {
        await _closePc();
        final pc = await createPeerConnection(_ice);
        _pc = pc;
        pc.onTrack = (e) {
          if (e.streams.isNotEmpty) renderer.srcObject = e.streams.first;
          onState(ListenState.live);
        };
        pc.onIceCandidate = (c) {
          if (c.candidate != null) chan.send('sig', {'t': 'ice-m', 'from': peer, 'c': _ice2map(c)});
        };
        pc.onConnectionState = (st) {
          if (st == RTCPeerConnectionState.RTCPeerConnectionStateFailed) onState(ListenState.failed);
        };
        await pc.setRemoteDescription(_toDesc(s['sdp']));
        final a = await pc.createAnswer({});
        await pc.setLocalDescription(a);
        chan.send('sig', {'t': 'answer', 'from': peer, 'sdp': _desc(await pc.getLocalDescription())});
      } else if (t == 'ice' && s['to'] == peer && _pc != null) {
        await _pc!.addCandidate(_toIce(s['c']));
      }
    } catch (e) {
      debugPrint('rtc $e');
      onState(ListenState.failed);
    }
  }

  Future<void> dispose() async {
    await stop();
    if (_init) await renderer.dispose();
  }
}
