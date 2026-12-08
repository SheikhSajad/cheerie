import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/links.dart';
import '../../core/messages.dart';
import '../../widgets/common.dart';
import 'org_controller.dart';

class OrgReminders extends ConsumerStatefulWidget {
  const OrgReminders({super.key});
  @override
  ConsumerState<OrgReminders> createState() => _S();
}

class _S extends ConsumerState<OrgReminders> {
  final _sent = <String>{};

  Widget _row(Map<String, dynamic> x, String key, String text) {
    final done = _sent.contains(key);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          leading: Avatar('${x['name']}'),
          title: Text('${x['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('+91 ${x['phone']}'),
          trailing: done
              ? const Pill('Sent ✓', color: C.ok)
              : WaButton(
                  small: true,
                  label: 'Remind',
                  onPressed: () {
                    setState(() => _sent.add(key));
                    openWhatsApp('${x['phone']}', text);
                  }),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(orgProvider);
    final s = c.s!;
    final p = s.plan;
    final k = s.nextK;
    final m = s.curMonth;
    final due = c.unpaid(m);
    final noKyc = c.members.where((x) => x['kyc_status'] == 'missing').toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Reminders')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (k != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('📅 Next live draw', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('${fmtDate(p.evDate(k))}, ${fmtTime(p.evDate(k))} · Draw ${k + 1}/${p.events}', style: const TextStyle(color: C.muted)),
                const SizedBox(height: 12),
                WaButton(label: 'Post to WhatsApp group', onPressed: () => openWhatsApp(null, Msg.draw(s))),
              ]),
            ),
          ),
        Section('Dues · ${p.monthName(m)}', trailing: Pill('${due.length} pending', color: due.isEmpty ? C.ok : C.bad)),
        if (due.isEmpty) const Card(child: ListTile(title: Text('Everyone has paid ✅'))),
        ...due.map((x) => _row(x, 'due:${x['id']}', Msg.due(s, '${x['name']}'))),
        if (noKyc.isNotEmpty) ...[
          Section('Aadhaar not submitted', trailing: Pill('${noKyc.length}', color: C.bad)),
          ...noKyc.map((x) => _row(x, 'kyc:${x['id']}', Msg.kyc('${x['name']}'))),
        ],
      ]),
    );
  }
}
