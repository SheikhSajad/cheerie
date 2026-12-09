import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/links.dart';
import '../../widgets/common.dart';
import 'member_controller.dart';

class MemberPayments extends ConsumerWidget {
  const MemberPayments({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(memberProvider);
    final s = c.s!;
    final p = s.plan;
    final paid = c.paid;
    final due = [for (var m = 0; m <= s.curMonth; m++) if (!paid.contains(m)) m];

    Future<void> pay(int m) async {
      final upi = p.upiId;
      if (upi == null || upi.isEmpty) {
        toast(context, 'Your organiser has not added a UPI ID — pay them directly.');
        return;
      }
      final ok = await openUpi(upiId: upi, payee: s.teamName, amount: p.instalment, note: '${p.name} ${p.monthName(m)} #${c.me['no']}');
      if (!ok && context.mounted) toast(context, 'No UPI app found. UPI ID: $upi');
    }

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: c.refresh,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Padding(padding: EdgeInsets.fromLTRB(4, 8, 4, 16), child: Text('Payments', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
          HeroCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(due.isEmpty ? 'All caught up ✓' : '${inr(p.instalment * due.length)} due',
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white)),
              const SizedBox(height: 4),
              Text('${paid.length} of ${p.months} months paid · ${inr(p.instalment)} a month', style: const TextStyle(color: Colors.white70)),
              if (p.appFee > 0) Text('${inr(p.monthly)} instalment + ${inr(p.appFee)} Kitty app fee', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              if (due.isNotEmpty && (p.upiId ?? '').isNotEmpty) ...[
                const SizedBox(height: 14),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: C.sun, foregroundColor: C.ink),
                  onPressed: () => pay(due.first),
                  icon: const Icon(Icons.qr_code_rounded),
                  label: Text('Pay ${p.monthName(due.first)} by UPI'),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('After paying, your organiser marks it as received — it then shows as paid here.', style: TextStyle(color: C.muted, fontSize: 13)),
          ),
          ...List.generate(p.months, (m) {
            final isPaid = paid.contains(m);
            final future = m > s.curMonth;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  leading: Icon(
                    isPaid ? Icons.check_circle_rounded : (future ? Icons.radio_button_unchecked_rounded : Icons.error_outline_rounded),
                    color: isPaid ? C.ok : (future ? C.line : C.warn),
                  ),
                  title: Text(p.monthName(m), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(isPaid ? 'Paid' : (future ? 'Upcoming' : 'Due')),
                  trailing: !isPaid && !future && (p.upiId ?? '').isNotEmpty
                      ? TextButton(onPressed: () => pay(m), child: Text('Pay ${inr(p.instalment)}'))
                      : Text(inr(p.instalment), style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            );
          }),
          if ((p.organiserWa ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            WaButton(
              label: 'Tell the organiser I paid',
              onPressed: () => openWhatsApp(p.organiserWa,
                  'I have paid ${inr(p.instalment)} for ${p.monthName(due.isEmpty ? s.curMonth : due.first)} — ${c.me['name']} (member #${c.me['no']}), ${p.name}.'),
            ),
          ],
        ]),
      ),
    );
  }
}
