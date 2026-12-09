import 'config.dart';
import 'format.dart';

Map<String, dynamic> asMap(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> asList(dynamic v) => v is List ? v.map(asMap).toList() : <Map<String, dynamic>>[];

/// A chit's schedule and maths, built from the `chit` object the server returns.
class Plan {
  Plan(this.c);
  final Map<String, dynamic> c;

  String get id => c['id'] as String;
  String get name => (c['name'] ?? '') as String;
  int get monthly => (c['monthly'] as num).toInt();
  int get months => (c['months'] as num).toInt();
  List<int> get dates => (c['dates'] as List).map((e) => (e as num).toInt()).toList();
  int get perDraw => (c['per_draw'] as num).toInt();
  String get drawTime => (c['draw_time'] ?? '17:00:00') as String;
  String? get upiId => c['upi_id'] as String?;
  String? get organiserWa => c['organiser_wa'] as String?;
  String get liveChannel => c['live_channel'] as String;

  /// Kitty app fee per member per month, when the organiser passes it on to members.
  static const appFeeRate = 5;
  String get feeMode => (c['fee_mode'] ?? 'pass') as String;
  int get appFee => feeMode == 'pass' ? appFeeRate : 0;
  int get instalment => monthly + appFee;
  DateTime get startMonth {
    final p = (c['start_month'] as String).split('-');
    return DateTime(int.parse(p[0]), int.parse(p[1]), 1);
  }

  int get events => months * dates.length;
  int get winnersPerMonth => dates.length * perDraw;
  double payout(int memberCount) => monthly * memberCount / winnersPerMonth;

  DateTime evDate(int k) {
    final t = drawTime.split(':');
    final s = startMonth;
    return DateTime(s.year, s.month + k ~/ dates.length, dates[k % dates.length], int.parse(t[0]), int.parse(t[1]));
  }

  DateTime monthDate(int m) => DateTime(startMonth.year, startMonth.month + m, 1);
  String monthName(int m) {
    final d = monthDate(m);
    return '${monthNames[d.month - 1]} ${d.year}';
  }
}

/// Shared shape of a chit state (both organiser and member get this from the server).
class ChitState {
  ChitState(this.s) : plan = Plan(asMap(s['chit']));
  final Map<String, dynamic> s;
  final Plan plan;

  String get teamName => (s['team_name'] ?? '') as String;
  int get memberCount => (s['member_count'] as num? ?? 0).toInt();
  List<Map<String, dynamic>> get draws => asList(s['draws']);
  Map<String, dynamic> get live => asMap(s['live']);
  List<String> get pool => (s['pool'] as List? ?? const []).map((e) => '$e').toList();
  bool get isLive => (live['phase'] ?? 'idle') != 'idle';
  int? get nextK => draws.length < plan.events ? draws.length : null;
  int get curMonth {
    final m = draws.length ~/ plan.dates.length;
    return m > plan.months - 1 ? plan.months - 1 : m;
  }

  List<Map<String, dynamic>> get liveWinners => asList(live['winners']);
}

/// Which winners are revealed right now and whether the wheel is spinning.
class LiveView {
  LiveView(this.revealed, this.spinning, this.leftMs);
  final List<Map<String, dynamic>> revealed;
  final bool spinning;
  final int leftMs;

  static LiveView of(Map<String, dynamic> live) {
    final w = asList(live['winners']);
    final spinAt = live['spin_at'] as String?;
    if (spinAt == null || w.isEmpty) return LiveView(w, false, 0);
    final end = DateTime.parse(spinAt).millisecondsSinceEpoch + AppConfig.spinMs;
    final now = Clock.now().millisecondsSinceEpoch;
    return now < end ? LiveView(w.sublist(0, w.length - 1), true, end - now) : LiveView(w, false, 0);
  }
}

/// Rebuilds a recorded draw from its timeline for the replay screen.
class ReplayFrame {
  ReplayFrame(this.spinning, this.revealed, this.endMs);
  final bool spinning;
  final List<Map<String, dynamic>> revealed;
  final int endMs;

  static ReplayFrame at(Map<String, dynamic> draw, int tMs) {
    final ev = asList(asMap(draw['timeline'])['events']);
    final spins = ev.where((e) => e['e'] == 'spin' && (e['t'] as num) <= tMs).toList();
    final last = spins.isEmpty ? null : spins.last;
    final spinning = last != null && tMs < (last['t'] as num) + AppConfig.spinMs;
    final revealedIds = spins.where((e) => tMs >= (e['t'] as num) + AppConfig.spinMs).map((e) => e['w']).toSet();
    final winners = asList(draw['winners']).where((w) => revealedIds.contains(w['id'])).toList();
    var end = 0;
    for (final e in ev) {
      final t = (e['t'] as num).toInt() + (e['e'] == 'spin' ? AppConfig.spinMs : 0);
      if (t > end) end = t;
    }
    return ReplayFrame(spinning, winners, end + 1500);
  }
}
