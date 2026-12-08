import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../widgets/common.dart';
import 'org_controller.dart';

class OrgPayments extends ConsumerStatefulWidget {
  const OrgPayments({super.key});
  @override
  ConsumerState<OrgPayments> createState() => _S();
}

class _S extends ConsumerState<OrgPayments> {
  int? _m;
  final _busy = <String>{};

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(orgProvider);
    final p = c.s!.plan;
    final m = (_m ?? c.s!.curMonth).clamp(0, p.months - 1);
    final members = c.members;
    final paid = c.paidCount(m);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
      SizedBox(
        height: 40,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: p.months,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (_, i) => ChoiceChip(label: Text(p.monthName(i)), selected: i == m, onSelected: (_) => setState(() => _m = i)),
        ),
      ),
      const SizedBox(height: 12),
      HeroCard(
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.monthName(m), style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text('${inr(paid * p.monthly)} collected', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
              Text('$paid of ${members.length} paid · ${inr((members.length - paid) * p.monthly)} pending', style: const TextStyle(color: Colors.white70)),
            ]),
          ),
          SizedBox(
            width: 56,
            height: 56,
            child: CircularProgressIndicator(
              value: members.isEmpty ? 0 : paid / members.length,
              strokeWidth: 6,
              color: C.sun,
              backgroundColor: Colors.white24,
            ),
          ),
        ]),
      ),
      const Padding(padding: EdgeInsets.fromLTRB(4, 12, 4, 8), child: Text('Tap a member to mark their payment as received.', style: TextStyle(color: C.muted, fontSize: 13))),
      if (members.isEmpty) const Empty(Icons.groups_rounded, 'No members yet'),
      ...members.map((x) {
        final id = '${x['id']}';
        final isPaid = c.isPaid(id, m);
        final busy = _busy.contains(id);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: CheckboxListTile(
              value: isPaid,
              activeColor: C.ok,
              onChanged: busy
                  ? null
                  : (_) async {
                      setState(() => _busy.add(id));
                      await guard(context, () => c.act('chit_org_toggle_pay', {'p_member': id, 'p_month': m}));
                      if (mounted) setState(() => _busy.remove(id));
                    },
              secondary: Avatar('${x['name']}', size: 36),
              title: Text('${x['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('#${x['no']} · ${isPaid ? 'Paid' : 'Not paid'}'),
            ),
          ),
        );
      }),
    ]);
  }
}
