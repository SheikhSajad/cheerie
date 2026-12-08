import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../widgets/common.dart';
import 'org_controller.dart';
import 'org_home.dart';
import 'org_live.dart';
import 'org_members.dart';
import 'org_payments.dart';
import 'org_settings.dart';
import 'plan_form.dart';

class OrgShell extends ConsumerStatefulWidget {
  const OrgShell({super.key});
  @override
  ConsumerState<OrgShell> createState() => _S();
}

class _S extends ConsumerState<OrgShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(orgProvider);
    if (c.loading && c.s == null) return const Scaffold(body: Loading());
    if (c.chitId == null) {
      if (c.error != null && c.home.isEmpty) return Scaffold(body: ErrorRetry(c.error!, c.load));
      return const NoChits();
    }
    if (c.s == null) return Scaffold(body: c.error != null ? ErrorRetry(c.error!, c.refresh) : const Loading());

    final pages = [
      OrgHome(onTab: (i) => setState(() => _tab = i)),
      const OrgMembers(),
      const OrgPayments(),
      const OrgLive(),
      const OrgSettings(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => showChitSwitcher(context, ref),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.s!.plan.name, overflow: TextOverflow.ellipsis),
                  Text(c.teamName, style: const TextStyle(fontSize: 12, color: C.muted, fontWeight: FontWeight.w500)),
                ]),
              ),
              const Icon(Icons.expand_more_rounded),
            ]),
          ),
        ),
      ),
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard_rounded), label: 'Home'),
          const NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups_rounded), label: 'Members'),
          const NavigationDestination(icon: Icon(Icons.payments_outlined), selectedIcon: Icon(Icons.payments_rounded), label: 'Payments'),
          NavigationDestination(
            icon: Badge(isLabelVisible: c.s!.isLive, backgroundColor: C.bad, label: const Text('LIVE'), child: const Icon(Icons.celebration_outlined)),
            selectedIcon: const Icon(Icons.celebration_rounded),
            label: 'Live draw',
          ),
          const NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings_rounded), label: 'Settings'),
        ],
      ),
    );
  }
}

Future<void> showChitSwitcher(BuildContext context, WidgetRef ref) async {
  final c = ref.read(orgProvider);
  await c.loadChits();
  if (!context.mounted) return;
  await sheet(context, (sc) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SheetHandle(),
      Text('Chits in ${c.teamName}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      ...c.chits.map((x) {
        final active = x['id'] == c.chitId;
        final live = x['live'] != null && x['live'] != 'idle';
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: active ? C.violet : C.line, width: active ? 1.6 : 1)),
            child: ListTile(
              onTap: () {
                Navigator.pop(sc);
                c.openChit(x['id'] as String);
              },
              title: Text('${x['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${x['members']} members · ${inr(x['monthly'] as num)}/month · ${x['draws_done']} draws done'),
              trailing: live ? const Pill('LIVE', color: C.bad) : (active ? const Icon(Icons.check_rounded, color: C.violet) : null),
            ),
          ),
        );
      }),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () {
          Navigator.pop(sc);
          Navigator.push(context, MaterialPageRoute(builder: (_) => const PlanScreen()));
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Start a new chit'),
      ),
    ]);
  });
}

class NoChits extends ConsumerWidget {
  const NoChits({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(orgProvider);
    return Scaffold(
      appBar: AppBar(title: Text(c.teamName.isEmpty ? 'Cheerie' : c.teamName), actions: [
        TextButton(onPressed: () => ref.read(sessionProvider).logout(), child: const Text('Log out')),
      ]),
      body: Center(
        child: Empty(
          Icons.celebration_rounded,
          'Welcome, ${firstName(c.organiser.isEmpty ? 'there' : c.organiser)}!',
          body: 'Start your first chit — set the monthly amount, the term and the draw dates. You can add members right after.',
          action: FilledButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PlanScreen())),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Start a chit'),
          ),
        ),
      ),
    );
  }
}
