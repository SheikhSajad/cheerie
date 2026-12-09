import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/plan.dart';
import '../../widgets/common.dart';
import 'org_controller.dart';

/// SBNApps only: every chit's app bills across all workspaces, payment confirmation and UPI settings.
class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});
  @override
  ConsumerState<AdminScreen> createState() => _S();
}

class _S extends ConsumerState<AdminScreen> {
  Map<String, dynamic>? _d;
  Object? _err;
  String _f = 'open';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await ref.read(orgProvider).ws('chit_admin_bills'));
      if (mounted) {
        setState(() {
          _d = r;
          _err = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  Future<void> _mark(Map<String, dynamic> b, String status) async {
    await guard(context, () => ref.read(orgProvider).ws('chit_admin_mark', {'p_chit': b['chit_id'], 'p_m': b['m'], 'p_status': status}),
        ok: status == 'paid' ? 'Marked paid' : (status == 'waived' ? 'Waived' : 'Marked due'));
    _load();
  }

  Future<void> _settings() async {
    final upi = TextEditingController(text: _d?['upi_id'] as String? ?? '');
    final payee = TextEditingController(text: _d?['payee'] as String? ?? 'SBNApps');
    await sheet(context, (sc) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SheetHandle(),
          const Text('Where organisers pay', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('Until a UPI ID is set, organisers see no Pay button and nothing becomes overdue.', style: TextStyle(color: C.muted, fontSize: 13)),
          const SizedBox(height: 12),
          TextField(controller: upi, decoration: const InputDecoration(labelText: 'Your UPI ID', hintText: 'sbnapps@okaxis')),
          const SizedBox(height: 12),
          TextField(controller: payee, decoration: const InputDecoration(labelText: 'Payee name shown in UPI apps')),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              final ok = await guard(sc, () async {
                await ref.read(orgProvider).ws('chit_admin_settings', {'p_upi': upi.text, 'p_payee': payee.text});
                return true;
              }, ok: 'Saved');
              if (ok == true && sc.mounted) Navigator.pop(sc);
              _load();
            },
            child: const Text('Save'),
          ),
        ]));
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      appBar: AppBar(title: const Text('SBNApps admin'), actions: [IconButton(onPressed: _settings, icon: const Icon(Icons.tune_rounded), tooltip: 'Payment settings')]),
      body: _err != null
          ? ErrorRetry(_err!, _load)
          : d == null
              ? const Loading()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    Row(children: [
                      Stat('Chits', '${d['chits']}'),
                      const SizedBox(width: 10),
                      Stat('Members', '${d['members']}'),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Stat('Collected', inr(d['collected'] as num)),
                      const SizedBox(width: 10),
                      Stat('Pending', inr(d['pending'] as num)),
                    ]),
                    if (d['upi_id'] == null) ...[
                      const SizedBox(height: 12),
                      Card(
                        color: C.sunLight,
                        child: ListTile(
                          leading: const Icon(Icons.info_rounded),
                          title: const Text('Add your UPI ID to start billing', style: TextStyle(fontWeight: FontWeight.w700)),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: _settings,
                        ),
                      ),
                    ] else
                      Padding(padding: const EdgeInsets.only(top: 10), child: Text('Organisers pay to ${d['upi_id']}', style: const TextStyle(color: C.muted))),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, children: [
                      for (final f in [('open', 'To check'), ('all', 'All')]) ChoiceChip(label: Text(f.$2), selected: _f == f.$1, onSelected: (_) => setState(() => _f = f.$1)),
                    ]),
                    const SizedBox(height: 8),
                    ...asList(d['bills']).where((b) => _f == 'all' || b['status'] == 'claimed' || b['status'] == 'due').map((b) {
                      final st = '${b['status']}';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Expanded(child: Text('${b['team']} · ${b['chit']}', style: const TextStyle(fontWeight: FontWeight.w800))),
                                Pill(st == 'claimed' ? 'Says paid' : st, color: st == 'paid' || st == 'waived' ? C.ok : (st == 'claimed' ? C.warn : C.bad)),
                              ]),
                              const SizedBox(height: 4),
                              Text('${b['month']} · ${b['members']} members · ${inr(b['amount'] as num)}${b['utr'] != null ? ' · UTR ${b['utr']}' : ''}',
                                  style: const TextStyle(color: C.muted)),
                              if (st != 'paid' && st != 'waived') ...[
                                const SizedBox(height: 8),
                                Row(children: [
                                  FilledButton(style: FilledButton.styleFrom(backgroundColor: C.ok, minimumSize: const Size(64, 38)), onPressed: () => _mark(b, 'paid'), child: const Text('Received')),
                                  const SizedBox(width: 8),
                                  OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(64, 38)), onPressed: () => _mark(b, 'waived'), child: const Text('Waive')),
                                  if (st == 'claimed') ...[
                                    const SizedBox(width: 8),
                                    TextButton(onPressed: () => _mark(b, 'due'), child: const Text('Not received')),
                                  ],
                                ]),
                              ],
                            ]),
                          ),
                        ),
                      );
                    }),
                    if (asList(d['bills']).isEmpty) const Empty(Icons.receipt_long_rounded, 'No bills yet', body: 'Bills appear when chits enter their second month.'),
                  ]),
                ),
    );
  }
}
