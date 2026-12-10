import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/plan.dart';
import '../../core/session.dart';
import '../../widgets/common.dart';
import 'org_controller.dart';
import 'admin_people.dart';
import 'admin_screen.dart';
import 'org_billing.dart';
import 'plan_form.dart';

class OrgSettings extends ConsumerWidget {
  const OrgSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(orgProvider);
    final p = c.s!.plan;
    Widget tile(IconData i, String t, String? sub, VoidCallback onTap, {Color? color}) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: ListTile(
              leading: Icon(i, color: color ?? C.violet),
              title: Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: color)),
              subtitle: sub == null ? null : Text(sub),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: onTap,
            ),
          ),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
      const Section('This chit'),
      tile(Icons.tune_rounded, 'Chit plan', '${inr(p.monthly)} × ${p.months} months · draws on ${p.dates.map(ord).join(' & ')} at ${fmtTime(p.evDate(0))}',
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlanScreen(plan: p)))),
      tile(Icons.receipt_long_rounded, 'Billing', c.billOverdue ? 'Overdue — tap to pay' : (c.billDue > 0 ? '${inr(c.billDue)} due' : '${inr(5)} per member per month · first month free'),
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrgBilling())), color: c.billOverdue ? C.bad : null),
      tile(Icons.delete_outline_rounded, 'Delete this chit', 'Only possible before the first draw', () async {
        if (!await confirm(context, 'Delete ${p.name}?', body: 'Members stay registered in your other chits. This cannot be undone.', yes: 'Delete', danger: true)) return;
        if (context.mounted) await guard(context, c.deleteChit, ok: 'Chit deleted');
      }, color: C.bad),
      const Section('Workspace'),
      tile(Icons.business_rounded, c.teamName, c.isOwner ? 'Rename your chit group' : 'Your chit group', () {
        if (!c.isOwner) return toast(context, 'Only the owner can rename the workspace.');
        _rename(context, c);
      }),
      tile(Icons.admin_panel_settings_rounded, 'Organisers', 'People who can manage your chits', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrganisersScreen()))),
      if (c.isAdmin) ...[
        const Section('SBNApps'),
        tile(Icons.groups_rounded, 'Admin: members & organisers', 'Everyone on Kitty, across all groups', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminPeopleScreen()))),
        tile(Icons.admin_panel_settings_rounded, 'Admin: all bills', 'Confirm payments, set your UPI ID', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminScreen()))),
      ],
      const Section('Account'),
      tile(Icons.password_rounded, 'Change password', 'Signed in as ${c.organiser}', () => _password(context, c)),
      tile(Icons.logout_rounded, 'Log out', null, () async {
        if (await confirm(context, 'Log out?', yes: 'Log out')) await ref.read(sessionProvider).logout();
      }, color: C.bad),
      const SizedBox(height: 12),
      const Center(child: Text('Kitty · by SBNApps', style: TextStyle(color: C.muted, fontSize: 12))),
    ]);
  }

  Future<void> _rename(BuildContext context, OrgController c) async {
    final t = TextEditingController(text: c.teamName);
    await sheet(context, (sc) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SheetHandle(),
          const Text('Workspace name', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          TextField(controller: t, textCapitalization: TextCapitalization.words),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              final ok = await guard(sc, () async {
                await c.ws('chit_org_rename_team', {'p_name': t.text.trim()});
                await c.loadChits();
                await c.refresh(quiet: true);
                return true;
              }, ok: 'Renamed');
              if (ok == true && sc.mounted) Navigator.pop(sc);
            },
            child: const Text('Save'),
          ),
        ]));
  }

  Future<void> _password(BuildContext context, OrgController c) async {
    final o = TextEditingController();
    final n = TextEditingController();
    await sheet(context, (sc) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SheetHandle(),
          const Text('Change password', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          TextField(controller: o, obscureText: true, decoration: const InputDecoration(labelText: 'Current password')),
          const SizedBox(height: 12),
          TextField(controller: n, obscureText: true, decoration: const InputDecoration(labelText: 'New password', helperText: 'At least 8 characters')),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              final ok = await guard(sc, () async {
                await c.ws('chit_org_change_password', {'p_old': o.text, 'p_new': n.text});
                return true;
              }, ok: 'Password changed — other devices are logged out');
              if (ok == true && sc.mounted) Navigator.pop(sc);
            },
            child: const Text('Change password'),
          ),
        ]));
  }
}

class OrganisersScreen extends ConsumerStatefulWidget {
  const OrganisersScreen({super.key});
  @override
  ConsumerState<OrganisersScreen> createState() => _OS();
}

class _OS extends ConsumerState<OrganisersScreen> {
  Map<String, dynamic>? _d;
  Object? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await ref.read(orgProvider).ws('chit_org_list_organisers'));
      setState(() {
        _d = r;
        _err = null;
      });
    } catch (e) {
      setState(() => _err = e);
    }
  }

  Future<void> _add() async {
    final c = ref.read(orgProvider);
    final name = TextEditingController();
    final email = TextEditingController();
    final pw = TextEditingController();
    await sheet(context, (sc) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SheetHandle(),
          const Text('Add an organiser', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('They can manage every chit in your workspace, including live draws. Share the password with them privately.', style: TextStyle(color: C.muted, fontSize: 13)),
          const SizedBox(height: 12),
          TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name')),
          const SizedBox(height: 12),
          TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
          const SizedBox(height: 12),
          TextField(controller: pw, decoration: const InputDecoration(labelText: 'Temporary password', helperText: 'At least 8 characters')),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              final ok = await guard(sc, () async {
                await c.ws('chit_org_add_organiser', {'p_name': name.text.trim(), 'p_login': email.text.trim().toLowerCase(), 'p_password': pw.text});
                return true;
              }, ok: 'Organiser added');
              if (ok == true && sc.mounted) Navigator.pop(sc);
            },
            child: const Text('Add organiser'),
          ),
        ]));
    _load();
  }

  Future<void> _reset(Map<String, dynamic> o) async {
    final c = ref.read(orgProvider);
    final pw = TextEditingController();
    await sheet(context, (sc) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SheetHandle(),
          Text('New password for ${o['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          TextField(controller: pw, decoration: const InputDecoration(labelText: 'New password', helperText: 'At least 8 characters')),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              final ok = await guard(sc, () async {
                await c.ws('chit_org_reset_organiser', {'p_id': o['id'], 'p_password': pw.text});
                return true;
              }, ok: 'Password reset — they are logged out everywhere');
              if (ok == true && sc.mounted) Navigator.pop(sc);
            },
            child: const Text('Set password'),
          ),
        ]));
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final owner = d?['my_role'] == 'owner';
    return Scaffold(
      appBar: AppBar(title: const Text('Organisers')),
      floatingActionButton: owner
          ? FloatingActionButton.extended(
              backgroundColor: C.violet, foregroundColor: Colors.white, onPressed: _add, icon: const Icon(Icons.person_add_rounded), label: const Text('Add'))
          : null,
      body: _err != null
          ? ErrorRetry(_err!, _load)
          : d == null
              ? const Loading()
              : ListView(padding: const EdgeInsets.all(16), children: [
                  if (!owner) const Padding(padding: EdgeInsets.only(bottom: 12), child: Text('Only the owner can add or remove organisers.', style: TextStyle(color: C.muted))),
                  ...asList(d['list']).map((o) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            leading: Avatar('${o['name']}'),
                            title: Text('${o['name']}${o['id'] == d['me'] ? ' (you)' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text('${o['login']}'),
                            trailing: o['role'] == 'owner'
                                ? const Pill('Owner')
                                : owner
                                    ? PopupMenuButton<String>(
                                        onSelected: (v) async {
                                          if (v == 'reset') return _reset(o);
                                          if (!await confirm(context, 'Remove ${o['name']}?', body: 'They lose access to all chits in this workspace.', yes: 'Remove', danger: true)) return;
                                          if (!context.mounted) return;
                                          await guard(context, () => ref.read(orgProvider).ws('chit_org_remove_organiser', {'p_id': o['id']}), ok: 'Removed');
                                          _load();
                                        },
                                        itemBuilder: (_) => const [
                                          PopupMenuItem(value: 'reset', child: Text('Reset password')),
                                          PopupMenuItem(value: 'remove', child: Text('Remove')),
                                        ],
                                      )
                                    : null,
                          ),
                        ),
                      )),
                ]),
    );
  }
}
