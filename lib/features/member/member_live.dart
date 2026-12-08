import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/plan.dart';
import '../../live/audio.dart';
import '../../widgets/common.dart';
import 'member_controller.dart';

class MemberLive extends ConsumerWidget {
  const MemberLive({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(memberProvider);
    final s = c.s!;
    final p = s.plan;

    if (!s.isLive) {
      final k = s.nextK;
      return SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Padding(padding: EdgeInsets.fromLTRB(4, 8, 4, 16), child: Text('Live draw', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
          HeroCard(
            child: Column(children: [
              const Icon(Icons.celebration_rounded, size: 48, color: C.sunLight),
              const SizedBox(height: 12),
              Text(k == null ? 'All draws are complete' : 'Next draw: ${fmtDate(p.evDate(k))}, ${fmtTime(p.evDate(k))}',
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
              if (k != null) ...[
                const SizedBox(height: 8),
                Ticker(ms: 1000, builder: (_) => Text('Starts in ${countdown(p.evDate(k))}', style: const TextStyle(color: C.sunLight, fontWeight: FontWeight.w700))),
                const SizedBox(height: 12),
                const Text('Keep the app open at draw time. Everyone sees the same draw at the same moment, and you can listen to the organiser live.',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
              ],
            ]),
          ),
          const SizedBox(height: 12),
          const Text("Missed a draw? Open Results to watch the replay with the organiser's audio.", textAlign: TextAlign.center, style: TextStyle(color: C.muted)),
        ]),
      );
    }

    final live = s.live;
    final k = (live['k'] as num?)?.toInt() ?? s.draws.length;
    final audioOn = live['audio_on'] == true;
    return SafeArea(
      child: Ticker(
        ms: 200,
        builder: (_) {
          final v = LiveView.of(live);
          final last = v.revealed.isEmpty ? null : v.revealed.last;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 16),
              child: Row(children: [
                const Expanded(child: Text('Live draw', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
                const Pill('● LIVE', color: C.bad),
              ]),
            ),
            HeroCard(
              child: Column(children: [
                Text('Draw ${k + 1} of ${p.events} · ${v.revealed.length}/${p.perDraw} winners',
                    style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                const SizedBox(height: 14),
                Drum(pool: s.pool, spinning: v.spinning, winner: last?['name'] as String?),
                const SizedBox(height: 14),
                Text(v.spinning ? 'Drawing…' : (last == null ? 'Waiting for the organiser to draw' : '🎉 Congratulations!'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ]),
            ),
            const SizedBox(height: 12),
            if (audioOn) _AudioCard(c) else const Card(child: ListTile(leading: Icon(Icons.mic_off_rounded), title: Text('No live audio for this draw'))),
            if (v.revealed.isNotEmpty) ...[
              const Section('Winners'),
              ...v.revealed.map((w) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        leading: Avatar('${w['name']}', winner: true),
                        title: Text('${w['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        trailing: w['id'] == c.meId ? const Pill('You!', color: C.ok) : null,
                      ),
                    ),
                  )),
            ],
            const SizedBox(height: 8),
            Text('${s.pool.length} members in the pot', textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
          ]);
        },
      ),
    );
  }
}

class _AudioCard extends StatelessWidget {
  const _AudioCard(this.c);
  final MemberController c;

  @override
  Widget build(BuildContext context) {
    final st = c.listenState;
    final label = switch (st) {
      ListenState.off => 'Listen to the organiser',
      ListenState.connecting => 'Connecting…',
      ListenState.waiting => 'Waiting for the organiser to speak…',
      ListenState.live => 'Listening live',
      ListenState.failed => "Couldn't connect — tap to retry",
    };
    final on = st != ListenState.off;
    return Card(
      child: ListTile(
        leading: Icon(st == ListenState.live ? Icons.volume_up_rounded : Icons.headphones_rounded, color: C.violet),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: const Text('Live audio from the organiser'),
        trailing: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(72, 40), backgroundColor: on ? C.muted : C.violet),
          onPressed: () async {
            if (st == ListenState.failed) {
              await c.toggleListen();
              await c.toggleListen();
            } else {
              await c.toggleListen();
            }
          },
          child: Text(on ? 'Stop' : 'Listen'),
        ),
      ),
    );
  }
}
