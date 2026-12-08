import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/plan.dart';
import '../../widgets/common.dart';
import '../../widgets/replay_screen.dart';
import 'member_controller.dart';

class MemberResults extends ConsumerWidget {
  const MemberResults({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(memberProvider);
    final s = c.s!;
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: c.refresh,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Padding(padding: EdgeInsets.fromLTRB(4, 8, 4, 8), child: Text('Results', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
          if (s.draws.isEmpty) const Empty(Icons.emoji_events_outlined, 'No draws yet', body: 'Winners appear here after each draw, with a replay.'),
          ...DrawList.items(context, s, meId: c.meId, pool: s.pool),
        ]),
      ),
    );
  }
}

/// Draw history, shared by member and organiser screens.
class DrawList {
  static List<Widget> items(BuildContext context, ChitState s, {String? meId, required List<String> pool}) {
    final p = s.plan;
    return s.draws.reversed.map((d) {
      final k = (d['k'] as num).toInt();
      final winners = asList(d['winners']);
      final hasReplay = asList(asMap(d['timeline'])['events']).isNotEmpty;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Draw ${k + 1} · ${p.monthName(k ~/ p.dates.length)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(fmtDate(p.evDate(k)), style: const TextStyle(color: C.muted, fontSize: 13)),
                  ]),
                ),
                if (hasReplay)
                  TextButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReplayScreen(plan: p, draw: d, pool: [...pool, ...winners.map((w) => '${w['name']}')]))),
                    icon: Icon(d['audio_path'] != null ? Icons.play_circle_rounded : Icons.replay_rounded),
                    label: const Text('Replay'),
                  ),
              ]),
              const SizedBox(height: 8),
              ...winners.map((w) => Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(children: [
                      Avatar('${w['name']}', size: 32, winner: true),
                      const SizedBox(width: 10),
                      Expanded(child: Text('${w['name']}', style: const TextStyle(fontWeight: FontWeight.w600))),
                      if (w['id'] == meId) const Pill('You', color: C.ok) else Text('#${w['no']}', style: const TextStyle(color: C.muted)),
                    ]),
                  )),
              const SizedBox(height: 6),
              Text('${inr(p.payout(s.memberCount))} each', style: const TextStyle(color: C.muted, fontSize: 13)),
            ]),
          ),
        ),
      );
    }).toList();
  }
}
