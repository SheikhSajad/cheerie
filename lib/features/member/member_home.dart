import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/links.dart';
import '../../widgets/common.dart';
import 'member_controller.dart';

class MemberHome extends ConsumerWidget {
  const MemberHome({super.key, required this.onTab});
  final void Function(int) onTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(memberProvider);
    final s = c.s!;
    final p = s.plan;
    final k = s.nextK;
    final payout = p.payout(s.memberCount);
    final m = s.curMonth;
    final paidNow = c.paid.contains(m);
    final wins = c.myWins;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: c.refresh,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 16),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Hi ${firstName('${c.me['name'] ?? ''}')} 👋', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                  Text('${s.teamName} · Member #${c.me['no'] ?? '-'}', style: const TextStyle(color: C.muted)),
                ]),
              ),
              Avatar('${c.me['name'] ?? ''}', size: 44, winner: wins.isNotEmpty),
            ]),
          ),
          if (s.isLive) ...[
            Material(
              color: C.bad,
              borderRadius: BorderRadius.circular(18),
              child: ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                onTap: () => onTab(1),
                leading: const Icon(Icons.sensors_rounded, color: Colors.white),
                title: const Text('The draw is LIVE now', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                subtitle: const Text('Tap to watch and listen', style: TextStyle(color: Colors.white70)),
                trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ),
            ),
            const SizedBox(height: 12),
          ],
          HeroCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white70)),
              const SizedBox(height: 10),
              if (k == null)
                const Text('All draws are complete 🎉', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white))
              else ...[
                Text('Draw ${k + 1} of ${p.events}', style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 4),
                Text('${fmtDate(p.evDate(k))} · ${fmtTime(p.evDate(k))}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 8),
                Ticker(ms: 1000, builder: (_) => Text('Starts in ${countdown(p.evDate(k))}', style: const TextStyle(color: C.sunLight, fontWeight: FontWeight.w700))),
              ],
              const SizedBox(height: 16),
              Text('${p.perDraw} winner${p.perDraw == 1 ? '' : 's'} per draw · ${inr(payout)} each', style: const TextStyle(color: Colors.white)),
            ]),
          ),
          const SizedBox(height: 12),
          if (wins.isNotEmpty)
            Card(
              color: C.sunLight,
              child: ListTile(
                leading: const Icon(Icons.emoji_events_rounded, color: C.ink),
                title: Text('You won draw ${(wins.first['k'] as num).toInt() + 1}!', style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text('${inr(payout)} · ${fmtDate(p.evDate((wins.first['k'] as num).toInt()))}'),
              ),
            ),
          if (wins.isNotEmpty) const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: Icon(paidNow ? Icons.check_circle_rounded : Icons.schedule_rounded, color: paidNow ? C.ok : C.warn),
              title: Text('${p.monthName(m)} instalment', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(paidNow ? 'Paid · ${inr(p.instalment)}' : '${inr(p.instalment)} due'),
              trailing: paidNow ? null : TextButton(onPressed: () => onTab(2), child: const Text('Pay')),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Stat('Members', '${s.memberCount}'),
            const SizedBox(width: 10),
            Stat('Draws done', '${s.draws.length}/${p.events}'),
            const SizedBox(width: 10),
            Stat('Paid', '${c.paid.length}/${p.months}'),
          ]),
          if (p.organiserWa != null && p.organiserWa!.isNotEmpty) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => openWhatsApp(p.organiserWa, 'Assalamu alaikum, this is ${c.me['name']} (member #${c.me['no']}) from ${p.name}.'),
              icon: const Icon(Icons.chat_rounded),
              label: const Text('Message the organiser'),
            ),
          ],
        ]),
      ),
    );
  }
}
