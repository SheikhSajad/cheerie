import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../widgets/common.dart';
import '../member/member_results.dart';
import 'org_controller.dart';
import 'org_billing.dart';
import 'org_reminders.dart';

class OrgHome extends ConsumerWidget {
  const OrgHome({super.key, required this.onTab});
  final void Function(int) onTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(orgProvider);
    final s = c.s!;
    final p = s.plan;
    final k = s.nextK;
    final m = s.curMonth;
    final n = c.members.length;
    final paid = c.paidCount(m);
    final kycPending = c.members.where((x) => x['kyc_status'] == 'pending').length;
    final kycMissing = c.members.where((x) => x['kyc_status'] == 'missing').length;

    return RefreshIndicator(
      onRefresh: c.refresh,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        HeroCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k == null ? 'All draws complete 🎉' : 'Next draw · ${k + 1} of ${p.events}', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
            if (k != null) ...[
              const SizedBox(height: 4),
              Text('${fmtDate(p.evDate(k))} · ${fmtTime(p.evDate(k))}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
              const SizedBox(height: 6),
              Ticker(ms: 1000, builder: (_) => Text('in ${countdown(p.evDate(k))}', style: const TextStyle(color: C.sunLight, fontWeight: FontWeight.w700))),
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: C.sun, foregroundColor: C.ink),
                onPressed: () => onTab(3),
                icon: Icon(s.isLive ? Icons.sensors_rounded : Icons.celebration_rounded),
                label: Text(s.isLive ? 'Live room is open' : 'Go to live draw'),
              ),
            ],
          ]),
        ),
        if (c.billOverdue) ...[
          const SizedBox(height: 12),
          Card(
            color: const Color(0xFFFDECEC),
            child: ListTile(
              leading: const Icon(Icons.receipt_long_rounded, color: C.bad),
              title: Text('App bill overdue · ${inr(c.billDue)}', style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text('Pay to keep running live draws'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrgBilling())),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(children: [
          Stat('Members', '$n'),
          const SizedBox(width: 10),
          Stat('Pot / month', inr(p.monthly * n)),
          const SizedBox(width: 10),
          Stat('Per winner', inr(n == 0 ? 0 : p.payout(n))),
        ]),
        const SizedBox(height: 12),
        if (n == 0)
          Card(
            child: ListTile(
              leading: const Icon(Icons.group_add_rounded, color: C.violet),
              title: const Text('Add your members', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('This plan needs ${p.events * p.perDraw} members so everyone wins once.'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => onTab(1),
            ),
          )
        else
          Card(
            child: ListTile(
              leading: Icon(paid == n ? Icons.check_circle_rounded : Icons.payments_rounded, color: paid == n ? C.ok : C.warn),
              title: Text('${p.monthName(m)}: $paid of $n paid', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(paid == n ? 'Everyone has paid' : '${inr((n - paid) * p.monthly)} still to collect'),
              trailing: paid == n ? null : const Icon(Icons.chevron_right_rounded),
              onTap: () => onTab(2),
            ),
          ),
        if (kycPending > 0 || kycMissing > 0) ...[
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: const Icon(Icons.badge_rounded, color: C.warn),
              title: Text(kycPending > 0 ? '$kycPending Aadhaar to verify' : '$kycMissing yet to submit Aadhaar', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text([if (kycPending > 0) '$kycPending waiting for you', if (kycMissing > 0) '$kycMissing not submitted'].join(' · ')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => onTab(1),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            leading: const Icon(Icons.notifications_active_rounded, color: C.violet),
            title: const Text('Reminders', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Draw announcement, dues and Aadhaar on WhatsApp'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrgReminders())),
          ),
        ),
        Section('Results', trailing: Text('${s.draws.length}/${p.events}', style: const TextStyle(color: C.muted))),
        if (s.draws.isEmpty) const Card(child: ListTile(title: Text('No draws yet'), subtitle: Text('Winners appear here after each live draw.'))),
        ...DrawList.items(context, s, pool: s.pool),
      ]),
    );
  }
}
