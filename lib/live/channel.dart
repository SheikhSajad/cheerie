import 'package:supabase_flutter/supabase_flutter.dart';

/// Realtime room for one chit's live draw. Same protocol as the web apps:
/// broadcast `poke` (someone changed the state — refetch) and `sig` (WebRTC
/// signalling), plus presence so the organiser can see who is listening.
class LiveChannel {
  LiveChannel(
    String name, {
    required String presenceKey,
    required Map<String, dynamic> presenceData,
    this.onPoke,
    this.onSignal,
    this.onPresence,
  }) {
    final c = Supabase.instance.client;
    _ch = c.channel('chit-live-$name', opts: RealtimeChannelConfig(self: false, key: presenceKey));
    _ch.onBroadcast(event: 'poke', callback: (_) => onPoke?.call());
    _ch.onBroadcast(event: 'sig', callback: (p) => onSignal?.call(_unwrap(p)));
    _ch.onPresenceSync((_) => onPresence?.call(_countMembers()));
    _ch.subscribe((status, err) async {
      if (status == RealtimeSubscribeStatus.subscribed) {
        ready = true;
        try {
          await _ch.track(presenceData);
        } catch (_) {}
        onPoke?.call();
      }
    });
  }

  late final RealtimeChannel _ch;
  bool ready = false;
  void Function()? onPoke;
  void Function(Map<String, dynamic>)? onSignal;
  void Function(int members)? onPresence;

  static Map<String, dynamic> _unwrap(Map<String, dynamic> p) {
    final inner = p['payload'];
    if (inner is Map && p.containsKey('event')) return Map<String, dynamic>.from(inner);
    return p;
  }

  int _countMembers() {
    var n = 0;
    try {
      for (final s in _ch.presenceState()) {
        if (s.presences.any((p) => p.payload['who'] == 'member')) n++;
      }
    } catch (_) {}
    return n;
  }

  void send(String event, Map<String, dynamic> payload) {
    if (!ready) return;
    _ch.sendBroadcastMessage(event: event, payload: payload);
  }

  void poke() => send('poke', {});

  Future<void> close() async {
    try {
      await Supabase.instance.client.removeChannel(_ch);
    } catch (_) {}
  }
}
