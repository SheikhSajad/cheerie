import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/links.dart';
import '../../widgets/common.dart';
import 'org_controller.dart';

/// The organiser's app bill: ₹5 per member per month (minimum ₹100), first month free.
class OrgBilling extends ConsumerStatefulWidget {
  const OrgBilling({super.key});
  @override
  ConsumerState<OrgBilling> createState() => _S();
}

class _S extends ConsumerState<OrgBilling> {
  @override
  void initState() {
    super.initState();
    ref.read(orgProvider).loadBilling();
  }

  Future<void> _pay(OrgController c, Map<String, dynamic> b) async {
    final p = c.s!.plan;
    final upi = c.billing['upi_id'] as String?;
    if (upi == null) return;
    final month = p.monthName((b['m'] as num).toInt());
    final opened = await openUpi(
      upiId: upi,
      payee: '${c.billing['payee'] ?? 'SBNApps'}',
      amount: (b['amount'] as num).toInt(),
      note: '${AppConfig.appName} ${p.name} $month',
    );
    if (!mounted) return;
    if (!opened) toast(context, 'No UPI app found. Pay ${inr(b['amount'] as num)} to $upi, then tap "I\'ve paid".');
    await _claim(c, b);
  }

  Future<void> _claim(OrgController c, Map<String, dynamic> b) async {
    final utr = TextEditingController();
    await sheet(context, (sc) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SheetHandle(),
          Text('Paid ${inr(b['amount'] as num)}?', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('Add the UPI reference number (UTR) from your payment app so we can match it quickly. It is optional.', style: TextStyle(color: C.muted, fontSize: 13)),
          const SizedBox(height: 12),
          TextField(controller: utr, decoration: const InputDecoration(labelText: 'UPI reference / UTR (optional)')),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              final ok = await guard(sc, () async {
                await c.ws('chit_org_bill_claim', {'p_chit': c.chitId, 'p_m': b['m'], 'p_utr': utr.text});
                await c.loadBilling();
                return true;
              }, ok: 'Thanks! We\'ll confirm it shortly.');
              if (ok == true && sc.mounted) Navigator.pop(sc);
            },
            child: const Text("I've paid"),
          ),
          TextButton(onPressed: () => Navigator.pop(sc), child: const Text('Not yet')),
        ]));
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(orgProvider);
    final b = c.billing;
    if (b.isEmpty) return Scaffold(appBar: AppBar(title: const Text('Billing')), body: const Loading());
    final p = c.s!.plan;
    final rate = (b['rate'] as num? ?? 5).toInt();
    final min = (b['min'] as num? ?? 100).toInt();
    final members = (b['members'] as num? ?? 0).toInt();
    final monthly = members * rate < min ? min : members * rate;
    final upi = b['upi_id'] as String?;
    final pass = b['fee_mode'] == 'pass';
    final due = c.bills.where((x) => x['status'] == 'due').toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Billing')),
      body: RefreshIndicator(
        onRefresh: c.loadBilling,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          HeroCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${AppConfig.appName} for ${p.name}', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(due.isEmpty ? 'All paid ✓' : '${inr(c.billDue)} due', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white)),
              const SizedBox(height: 4),
              Text('$members members × ${inr(rate)} = ${inr(monthly)} a month${members * rate < min ? ' (minimum ${inr(min)})' : ''}',
                  style: const TextStyle(color: Colors.white)),
              const Text('The first month of every chit is free.', style: TextStyle(color: Colors.white70, fontSize: 12)),
              if (c.billOverdue) ...[
                const SizedBox(height: 10),
                const Pill('Overdue — live draws are paused until paid', color: C.sunLight),
              ],
            ]),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(children: [
              RadioListTile<bool>(
                value: true,
                groupValue: pass,
                onChanged: (_) => guard(context, () => c.ws('chit_org_set_fee_mode', {'p_chit': c.chitId, 'p_mode': 'pass'}).then((_) => c.refresh(quiet: true)).then((_) => c.loadBilling())),
                title: Text('Members pay it (+${inr(rate)} on each instalment)', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Members see ${inr(p.monthly + rate)} = ${inr(p.monthly)} + ${inr(rate)} app fee'),
              ),
              const Divider(height: 1),
              RadioListTile<bool>(
                value: false,
                groupValue: pass,
                onChanged: (_) => guard(context, () => c.ws('chit_org_set_fee_mode', {'p_chit': c.chitId, 'p_mode': 'absorb'}).then((_) => c.refresh(quiet: true)).then((_) => c.loadBilling())),
                title: const Text('I pay it myself', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Members see just ${inr(p.monthly)}'),
              ),
            ]),
          ),
          if (pass)
            const Padding(
              padding: EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Text('If you pass the fee on, mention it in your chit agreement so members know about it.', style: TextStyle(color: C.muted, fontSize: 12)),
            ),
          const Section('Bills'),
          if (c.bills.isEmpty)
            Card(child: ListTile(title: const Text('No bills yet'), subtitle: Text('Billing starts when the chit begins in ${p.monthName(0)}.'))),
          ...c.bills.map((x) {
            final m = (x['m'] as num).toInt();
            final st = '${x['status']}';
            final (label, color) = switch (st) {
              'free' => ('Free', C.ok),
              'paid' => ('Paid', C.ok),
              'waived' => ('Waived', C.ok),
              'claimed' => ('Checking', C.warn),
              _ => ('Due', C.bad),
            };
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  title: Text(p.monthName(m), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${x['members']} members · ${st == 'free' ? 'first month free' : inr(x['amount'] as num)}'),
                  trailing: st == 'due' && upi != null
                      ? FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(72, 40)), onPressed: () => _pay(c, x), child: Text('Pay ${inr(x['amount'] as num)}'))
                      : Pill(label, color: color),
                ),
              ),
            );
          }),
          if (upi == null && due.isNotEmpty)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Online payment is being set up — nothing to do for now.', style: TextStyle(color: C.muted)),
            ),
        ]),
      ),
    );
  }
}
