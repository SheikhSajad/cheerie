import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api.dart';
import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/plan.dart';
import '../../core/session.dart';
import '../../live/audio.dart';
import '../../live/channel.dart';

class MemberController extends ChangeNotifier {
  MemberController(this.token, this.onExpired);
  final String token;
  final VoidCallback onExpired;

  ChitState? s;
  Object? error;
  bool loading = true;
  String? chitId;

  LiveChannel? _chan;
  String? _chanName;
  Listener? listener;
  ListenState listenState = ListenState.off;
  Timer? _poll, _debounce, _spinEnd;
  bool _disposed = false;

  Map<String, dynamic> get me => asMap(s?.s['me']);
  String get meId => (me['id'] ?? '') as String;
  String get kycStatus => (me['kyc_status'] ?? 'missing') as String;
  Set<int> get paid => ((s?.s['paid'] as List?) ?? const []).map((e) => (e as num).toInt()).toSet();
  List<Map<String, dynamic>> get myChits => asList(s?.s['my_chits']);

  /// Draws this member has won (normally zero or one).
  List<Map<String, dynamic>> get myWins =>
      (s?.draws ?? const []).where((d) => asList(d['winners']).any((w) => w['id'] == meId)).toList();

  Future<void> load() async {
    chitId ??= await ChitPref.get();
    await refresh();
    _poll = Timer.periodic(const Duration(seconds: 20), (_) {
      if (s?.isLive == true || _chan == null || !_chan!.ready) refresh(quiet: true);
    });
  }

  Future<void> refresh({bool quiet = false}) async {
    if (!quiet) {
      loading = s == null;
      error = null;
      _notify();
    }
    try {
      final sent = DateTime.now();
      final r = asMap(await api.rpc('chit_member_state', {'p_token': token, 'p_chit': chitId}));
      Clock.sync(r['server_now'] as String, sent, DateTime.now());
      s = ChitState(r);
      chitId = s!.plan.id;
      error = null;
      _ensureChannel();
      _scheduleSpinEnd();
    } catch (e) {
      if (e is ApiException && e.code == 'SESSION_EXPIRED') {
        onExpired();
        return;
      }
      if (s == null || !quiet) error = e;
    } finally {
      loading = false;
      _notify();
    }
  }

  void _scheduleSpinEnd() {
    _spinEnd?.cancel();
    final v = LiveView.of(s!.live);
    if (v.spinning) _spinEnd = Timer(Duration(milliseconds: v.leftMs + 50), _notify);
  }

  void _pokeSoon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () => refresh(quiet: true));
  }

  void _ensureChannel() {
    final name = s!.plan.liveChannel;
    if (_chanName == name) return;
    _teardownChannel();
    _chanName = name;
    _chan = LiveChannel(
      name,
      presenceKey: meId,
      presenceData: {'who': 'member', 'name': me['name']},
      onPoke: _pokeSoon,
      onSignal: (m) => listener?.handle(m),
    );
  }

  void _teardownChannel() {
    listener?.dispose();
    listener = null;
    listenState = ListenState.off;
    _chan?.close();
    _chan = null;
    _chanName = null;
  }

  Future<void> switchChit(String id) async {
    if (id == chitId) return;
    chitId = id;
    await ChitPref.set(id);
    s = null;
    _teardownChannel();
    loading = true;
    _notify();
    await refresh();
  }

  Future<void> toggleListen() async {
    if (_chan == null) return;
    if (listener?.on == true) {
      await listener!.stop();
      return;
    }
    listener ??= Listener(_chan!, (st) {
      listenState = st;
      _notify();
    });
    await listener!.start();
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
    _teardownChannel();
    super.dispose();
  }
}

final memberProvider = ChangeNotifierProvider.autoDispose<MemberController>((ref) {
  final session = ref.read(sessionProvider);
  return MemberController(session.token!, () => session.logout(remote: false))..load();
});

String audioUrl(String path) => '${AppConfig.supabaseUrl}/storage/v1/object/public/chit-audio/$path';
