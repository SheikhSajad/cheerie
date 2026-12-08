import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/links.dart';
import '../../core/messages.dart';
import '../../core/plan.dart';
import '../../widgets/common.dart';
import 'org_controller.dart';

/// The organiser's live draw console: open the room (with live audio and a
/// recording), draw winners one by one, then publish.
class OrgLive extends ConsumerStatefulWidget {
  const OrgLive({super.key});
  @override
  ConsumerState<OrgLive> createState() => _S();
}

class _S extends ConsumerState<OrgLive> {
  bool _audio = true;
  bool _muted = false;

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(orgProvider);
    final s = c.s!;
    final p = s.plan;
    final k = s.nextK;

    if (k == null) {
      return ListView(padding: const EdgeInsets.all(16), children: [
        const Empty(Icons.emoji_events_rounded, 'All draws are complete', body: 'Every member has won once. See Results on the Home tab.'),
      ]);
    }

    if (!s.isLive) {
      final d = p.evDate(k);
      return ListView(padding: const EdgeInsets.all(16), children: [
        HeroCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Draw ${k + 1} of ${p.events}', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('${fmtDate(d)} · ${fmtTime(d)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
            const SizedBox(height: 6),
            Ticker(ms: 1000, builder: (_) => Text('Starts in ${countdown(d)}', style: const TextStyle(color: C.sunLight, fontWeight: FontWeight.w700))),
            const SizedBox(height: 10),
            Text('${p.perDraw} winner${p.perDraw == 1 ? '' : 's'} · ${inr(p.payout(c.members.length))} each · ${s.pool.length} in the pot',
                style: const TextStyle(color: Colors.white)),
          ]),
        ),
        const SizedBox(height: 12),
        Card(
          child: SwitchListTile(
            value: _audio,
            onChanged: (v) => setState(() => _audio = v),
            secondary: const Icon(Icons.mic_rounded, color: C.violet),
            title: const Text('Speak live to members', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Members hear you in the app. Your audio is recorded for the replay.'),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: c.busy || c.members.isEmpty
              ? null
              : () async {
                  try {
                    final warn = await c.openRoom(audio: _audio);
                    if (mounted) toast(context, warn ?? 'Live room is open — members can join now');
                  } catch (e) {
                    if (mounted) toast(context, '$e');
                  }
                },
          icon: const Icon(Icons.sensors_rounded),
          label: Text(c.busy ? 'Opening…' : 'Open the live room'),
        ),
        if (c.members.isEmpty) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Add members first.', textAlign: TextAlign.center, style: TextStyle(color: C.muted))),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => openWhatsApp(null, Msg.draw(s)),
          icon: const Icon(Icons.campaign_rounded),
          label: const Text('Announce on WhatsApp'),
        ),
        const SizedBox(height: 16),
        const Text(
          'When you open the room, every member with the app open sees the same draw at the same moment. Winners are picked at random by the server.',
          textAlign: TextAlign.center,
          style: TextStyle(color: C.muted, fontSize: 13),
        ),
      ]);
    }

    final live = s.live;
    final liveK = (live['k'] as num?)?.toInt() ?? k;
    final audioOn = live['audio_on'] == true;
    return Ticker(
      ms: 200,
      builder: (_) {
        final v = LiveView.of(live);
        final all = s.liveWinners;
        final done = all.length >= p.perDraw;
        final last = v.revealed.isEmpty ? null : v.revealed.last;
        return ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            const Pill('● LIVE', color: C.bad),
            const SizedBox(width: 8),
            Pill('${c.present} watching'),
            const SizedBox(width: 8),
            if (c.broadcaster != null) Pill('${c.listeners} listening', color: C.ok),
          ]),
          const SizedBox(height: 12),
          HeroCard(
            child: Column(children: [
              Text('Draw ${liveK + 1} · ${all.length}/${p.perDraw} winners', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              Drum(pool: s.pool.isEmpty ? all.map((w) => '${w['name']}').toList() : s.pool, spinning: v.spinning, winner: last?['name'] as String?),
              const SizedBox(height: 16),
              if (!done)
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: C.sun, foregroundColor: C.ink, minimumSize: const Size(double.infinity, 56)),
                  onPressed: c.busy || v.spinning ? null : () => guard(context, c.spin),
                  icon: const Icon(Icons.casino_rounded),
                  label: Text(v.spinning ? 'Drawing…' : 'Draw winner ${all.length + 1}'),
                )
              else
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: C.violet, minimumSize: const Size(double.infinity, 56)),
                  onPressed: c.busy || v.spinning
                      ? null
                      : () async {
                          if (!await confirm(context, 'Publish the result?', body: 'Winners are saved and the live room closes.', yes: 'Publish')) return;
                          try {
                            final warn = await c.finish();
                            if (!mounted) return;
                            toast(context, warn ?? 'Result published 🎉');
                            final d = c.s!.draws.isEmpty ? null : c.s!.draws.last;
                            if (d != null && await confirm(context, 'Share the winners on WhatsApp?', yes: 'Share')) {
                              openWhatsApp(null, Msg.results(c.s!, d));
                            }
                          } catch (e) {
                            if (mounted) toast(context, '$e');
                          }
                        },
                  icon: const Icon(Icons.check_circle_rounded),
                  label: Text(c.busy ? 'Publishing…' : 'Publish result'),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: Icon(c.broadcaster == null ? Icons.mic_off_rounded : (_muted ? Icons.mic_off_rounded : Icons.mic_rounded),
                  color: c.broadcaster == null ? C.muted : (_muted ? C.warn : C.ok)),
              title: Text(c.broadcaster == null ? (audioOn ? 'Mic is on another device' : 'Live audio is off') : (_muted ? 'Muted' : 'You are live'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(c.recorder.active ? 'Recording for the replay' : 'Not recording'),
              trailing: Wrap(spacing: 4, children: [
                if (c.broadcaster != null)
                  IconButton(
                    tooltip: _muted ? 'Unmute' : 'Mute',
                    onPressed: () {
                      setState(() => _muted = !_muted);
                      c.muted(_muted);
                    },
                    icon: Icon(_muted ? Icons.mic_rounded : Icons.mic_off_rounded),
                  ),
                TextButton(
                  onPressed: () async {
                    final warn = await guard(context, () => c.setMic(c.broadcaster == null));
                    if (warn != null && mounted) toast(context, warn);
                  },
                  child: Text(c.broadcaster == null ? 'Turn on' : 'Turn off'),
                ),
              ]),
            ),
          ),
          if (v.revealed.isNotEmpty) ...[
            const Section('Winners'),
            ...v.revealed.map((w) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(child: ListTile(leading: Avatar('${w['name']}', winner: true), title: Text('${w['name']}', style: const TextStyle(fontWeight: FontWeight.w700)))),
                )),
          ],
          const SizedBox(height: 8),
          if (all.isEmpty)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: C.bad),
              onPressed: () async {
                if (!await confirm(context, 'Close the live room?', body: 'No winners have been drawn, so nothing is lost.', yes: 'Close room', danger: true)) return;
                if (mounted) await guard(context, c.cancelRoom);
              },
              child: const Text('Close room without drawing'),
            ),
        ]);
      },
    );
  }
}
