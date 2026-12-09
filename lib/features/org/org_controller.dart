import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/plan.dart';
import '../../core/session.dart';
import '../../live/audio.dart';
import '../../live/channel.dart';
import '../../live/recorder.dart';

class OrgController extends ChangeNotifier {
  OrgController(this.token, this.onExpired);
  final String token;
  final VoidCallback onExpired;

  // workspace
  Map<String, dynamic> home = {};
  String get organiser => (home['organiser'] ?? '') as String;
  String get role => (home['role'] ?? 'organiser') as String;
  bool get isOwner => role == 'owner';
  String get teamName => (home['team_name'] ?? '') as String;
  List<Map<String, dynamic>> get chits => asList(home['chits']);
  bool get isAdmin => home['is_admin'] == true;

  // Kitty billing for the open chit
  Map<String, dynamic> billing = {};
  bool get billOverdue => billing['overdue'] == true;
  List<Map<String, dynamic>> get bills => asList(billing['bills']);
  int get billDue => bills.where((b) => b['status'] == 'due').fold(0, (a, b) => a + (b['amount'] as num).toInt());

  Future<void> loadBilling() async {
    if (chitId == null) return;
    try {
      billing = asMap(await api.rpc('chit_org_billing', {'p_token': token, 'p_chit': chitId}));
      _notify();
    } catch (_) {}
  }

  // open chit
  String? chitId;
  ChitState? s;
  Object? error;
  bool loading = true;

  List<Map<String, dynamic>> get members => asList(s?.s['members']);
  Set<String> _paid = {};
  bool isPaid(String member, int month) => _paid.contains('$member:$month');
  List<Map<String, dynamic>> unpaid(int m) => members.where((x) => !isPaid('${x['id']}', m)).toList();
  int paidCount(int m) => members.where((x) => isPaid('${x['id']}', m)).length;

  // live room
  LiveChannel? _chan;
  String? _chanName;
  Broadcaster? broadcaster;
  final recorder = DrawRecorder();
  int listeners = 0;
  int present = 0;
  int _t0 = 0;
  List<Map<String, dynamic>> _events = [];
  bool busy = false;

  Timer? _poll, _debounce, _spinEnd;
  bool _disposed = false;

  Future<void> load() async {
    try {
      await loadChits();
      final pref = await ChitPref.get();
      final ids = chits.map((c) => c['id']).toSet();
      chitId = ids.contains(pref) ? pref : (chits.isEmpty ? null : chits.first['id'] as String);
      if (chitId != null) await refresh();
    } catch (e) {
      _fail(e);
    } finally {
      loading = false;
      _notify();
    }
    _poll = Timer.periodic(const Duration(seconds: 30), (_) {
      if (chitId != null && (_chan == null || !_chan!.ready)) refresh(quiet: true);
    });
  }

  Future<void> loadChits() async {
    home = asMap(await api.rpc('chit_org_chits', {'p_token': token}));
    _notify();
  }

  Future<void> refresh({bool quiet = false}) async {
    if (chitId == null) return;
    if (!quiet) {
      error = null;
      _notify();
    }
    try {
      final sent = DateTime.now();
      final r = asMap(await api.rpc('chit_org_state', {'p_token': token, 'p_chit': chitId}));
      Clock.sync(r['server_now'] as String, sent, DateTime.now());
      s = ChitState(r);
      _paid = (r['payments'] as List? ?? const []).map((e) => '${e[0]}:${e[1]}').toSet();
      error = null;
      if (!quiet || billing.isEmpty) loadBilling();
      _ensureChannel();
      _spinEnd?.cancel();
      final v = LiveView.of(s!.live);
      if (v.spinning) _spinEnd = Timer(Duration(milliseconds: v.leftMs + 50), _notify);
    } catch (e) {
      _fail(e);
      if (e is ApiException && e.code == 'CHIT_NOT_FOUND') {
        chitId = null;
        s = null;
        await loadChits();
      }
    } finally {
      loading = false;
      _notify();
    }
  }

  void _fail(Object e) {
    if (e is ApiException && e.code == 'SESSION_EXPIRED') {
      onExpired();
      return;
    }
    if (s == null) error = e;
  }

  Future<void> openChit(String id) async {
    if (id == chitId) return;
    await _stopLiveMedia();
    _teardownChannel();
    chitId = id;
    s = null;
    billing = {};
    loading = true;
    await ChitPref.set(id);
    _notify();
    await refresh();
  }

  /// Calls an organiser RPC for the open chit, then refreshes and tells every
  /// connected device to refresh too.
  Future<dynamic> act(String fn, [Map<String, dynamic> args = const {}]) async {
    final r = await api.rpc(fn, {'p_token': token, 'p_chit': chitId, ...args});
    await refresh(quiet: true);
    _chan?.poke();
    return r;
  }

  /// Aadhaar decision for a member (a person-level call, not tied to the chit).
  Future<bool> setKyc(String id, String status) async {
    await ws('chit_org_set_kyc', {'p_id': id, 'p_status': status});
    await refresh(quiet: true);
    _chan?.poke();
    return true;
  }

  /// Calls a workspace-level RPC (no chit).
  Future<dynamic> ws(String fn, [Map<String, dynamic> args = const {}]) => api.rpc(fn, {'p_token': token, ...args});

  Future<String> createChit(Map<String, dynamic> plan) async {
    final id = '${await ws('chit_org_create_chit', {'p': plan})}';
    await loadChits();
    await openChit(id);
    return id;
  }

  Future<void> deleteChit() async {
    await ws('chit_org_delete_chit', {'p_chit': chitId});
    await _stopLiveMedia();
    _teardownChannel();
    chitId = null;
    s = null;
    await loadChits();
    if (chits.isNotEmpty) await openChit(chits.first['id'] as String);
    _notify();
  }

  // ---------- realtime ----------
  void _ensureChannel() {
    final name = s!.plan.liveChannel;
    if (_chanName == name) return;
    _teardownChannel();
    _chanName = name;
    _chan = LiveChannel(
      name,
      presenceKey: 'organiser',
      presenceData: {'who': 'organiser'},
      onPoke: () {
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 250), () => refresh(quiet: true));
      },
      onSignal: (m) => broadcaster?.handle(m),
      onPresence: (n) {
        present = n;
        _notify();
      },
    );
  }

  void _teardownChannel() {
    _chan?.close();
    _chan = null;
    _chanName = null;
    present = 0;
  }

  // ---------- live draw ----------
  String get _lvKey => 'kitty_lv_$chitId';

  Future<void> _saveTimeline() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_lvKey, jsonEncode({'t0': _t0, 'events': _events}));
  }

  Future<void> _loadTimeline() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_lvKey);
    if (raw == null) return;
    final m = asMap(jsonDecode(raw));
    _t0 = (m['t0'] as num? ?? 0).toInt();
    _events = asList(m['events']);
  }

  Future<void> _clearTimeline() async {
    _t0 = 0;
    _events = [];
    final p = await SharedPreferences.getInstance();
    await p.remove(_lvKey);
  }

  int get _now => DateTime.now().millisecondsSinceEpoch;

  Future<String?> _startMic() async {
    try {
      broadcaster = await Broadcaster.start(_chan!);
      broadcaster!.onListeners = () {
        listeners = broadcaster?.listeners ?? 0;
        _notify();
      };
      return null;
    } catch (e) {
      broadcaster = null;
      return "Microphone not available — allow mic access, or continue without audio.";
    }
  }

  Future<void> _stopMic() async {
    final b = broadcaster;
    broadcaster = null;
    listeners = 0;
    await b?.close();
  }

  Future<void> _stopLiveMedia() async {
    await _stopMic();
    if (recorder.active) await recorder.stop();
  }

  /// Opens the live room. Returns a warning to show, if any.
  Future<String?> openRoom({required bool audio}) async {
    busy = true;
    _notify();
    String? warn;
    try {
      if (audio) {
        warn = await _startMic();
        if (broadcaster != null && !await recorder.start()) {
          warn = 'Live audio is on, but recording failed on this device — there will be no audio replay.';
        }
      }
      _t0 = _now;
      _events = [];
      await _saveTimeline();
      await act('chit_org_live_open', {'p_audio': broadcaster != null});
      broadcaster?.announce();
      return warn;
    } catch (e) {
      await _stopLiveMedia();
      rethrow;
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> spin() async {
    busy = true;
    _notify();
    try {
      if (_t0 == 0) await _loadTimeline();
      if (_t0 == 0) _t0 = _now;
      final before = s!.liveWinners.length;
      await act('chit_org_live_spin');
      final w = s!.liveWinners;
      if (w.length > before) {
        _events.add({'t': _now - _t0, 'e': 'spin', 'w': w[before]['id']});
        await _saveTimeline();
      }
    } finally {
      busy = false;
      _notify();
    }
  }

  /// Publishes the result. Returns a warning if the audio upload failed.
  Future<String?> finish() async {
    busy = true;
    _notify();
    try {
      if (_t0 == 0) await _loadTimeline();
      final k = (s!.live['k'] as num?)?.toInt() ?? s!.draws.length;
      final audio = await recorder.stop();
      await _stopMic();
      await act('chit_org_live_finish', {
        'p_timeline': {'events': _events, 'audio': audio != null}
      });
      await _clearTimeline();
      if (audio != null) {
        try {
          await api.fn('upload_audio', {'token': token, 'chit': chitId, 'k': k, 'audio': audio});
          await refresh(quiet: true);
          _chan?.poke();
        } catch (e) {
          return "Result published, but the audio recording couldn't be uploaded (${errText(e)}).";
        }
      }
      return null;
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> cancelRoom() async {
    await _stopLiveMedia();
    await _clearTimeline();
    await act('chit_org_live_cancel');
  }

  Future<String?> setMic(bool on) async {
    if (on) {
      final warn = await _startMic();
      if (broadcaster == null) return warn;
      await act('chit_org_live_audio', {'p_on': true});
      broadcaster!.announce();
      if (!recorder.active) await recorder.start();
      return null;
    } else {
      await _stopMic();
      await act('chit_org_live_audio', {'p_on': false});
      return null;
    }
  }

  void muted(bool m) {
    broadcaster?.setMuted(m);
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    _debounce?.cancel();
    _spinEnd?.cancel();
    _stopMic();
    recorder.dispose();
    _teardownChannel();
    super.dispose();
  }
}

final orgProvider = ChangeNotifierProvider.autoDispose<OrgController>((ref) {
  final session = ref.read(sessionProvider);
  return OrgController(session.token!, () => session.logout(remote: false))..load();
});
