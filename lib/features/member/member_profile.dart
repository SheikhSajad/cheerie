import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../widgets/common.dart';
import 'member_controller.dart';

class MemberProfile extends ConsumerWidget {
  const MemberProfile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(memberProvider);
    final me = c.me;
    final kyc = c.kycStatus;
    return SafeArea(
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const SizedBox(height: 12),
        Center(child: Avatar('${me['name']}', size: 72, winner: c.myWins.isNotEmpty)),
        const SizedBox(height: 10),
        Center(child: Text('${me['name']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
        Center(child: Text('+91 ${me['phone']} · Member #${me['no']}', style: const TextStyle(color: C.muted))),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            leading: Icon(kyc == 'verified' ? Icons.verified_rounded : Icons.hourglass_top_rounded, color: kyc == 'verified' ? C.ok : C.warn),
            title: const Text('Aadhaar', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(kyc == 'verified'
                ? 'Verified · ${me['kyc_masked'] ?? ''}'
                : 'Submitted · waiting for the organiser to verify'),
          ),
        ),
        const Section('My chits'),
        ...c.myChits.map((x) {
          final active = x['id'] == c.chitId;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: active ? C.violet : C.line, width: active ? 1.6 : 1)),
              child: ListTile(
                onTap: active ? null : () => c.switchChit(x['id'] as String),
                title: Text('${x['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${x['team_name']} · ${inr(x['monthly'] as num)}/month · ${x['draws_done']} draws done'),
                trailing: active ? const Pill('Open') : (x['live'] != null && x['live'] != 'idle' ? const Pill('LIVE', color: C.bad) : const Icon(Icons.chevron_right_rounded)),
              ),
            ),
          );
        }),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: C.bad),
          onPressed: () async {
            if (await confirm(context, 'Log out?', yes: 'Log out')) await ref.read(sessionProvider).logout();
          },
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Log out'),
        ),
        const SizedBox(height: 12),
        const Center(child: Text('Cheerie · by SBNApps', style: TextStyle(color: C.muted, fontSize: 12))),
      ]),
    );
  }
}
