import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/errors.dart';
import '../../core/links.dart';
import '../../core/messages.dart';
import '../../core/plan.dart';
import '../../widgets/common.dart';
import 'org_controller.dart';

class OrgMembers extends ConsumerStatefulWidget {
  const OrgMembers({super.key});
  @override
  ConsumerState<OrgMembers> createState() => _S();
}

class _S extends ConsumerState<OrgMembers> {
  String _q = '';
  String _f = 'all';

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(orgProvider);
    final all = c.members;
    final list = all.where((x) {
      if (_f != 'all' && x['kyc_status'] != _f) return false;
      if (_q.isEmpty) return true;
      final q = _q.toLowerCase();
      return '${x['name']}'.toLowerCase().contains(q) || '${x['phone']}'.contains(q) || '${x['no']}' == q;
    }).toList();
    final wonIds = c.s!.draws.expand((d) => asList(d['winners']).map((w) => w['id'])).toSet();
    int count(String st) => all.where((x) => x['kyc_status'] == st).length;

    return Scaffold(
      backgroundColor: C.bg,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: C.violet,
        foregroundColor: Colors.white,
        onPressed: () => editMember(context, ref, null),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add member'),
      ),
      body: RefreshIndicator(
        onRefresh: c.refresh,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
          Row(children: [
            Expanded(
              child: TextField(
                onChanged: (v) => setState(() => _q = v.trim()),
                decoration: const InputDecoration(hintText: 'Search name, phone or #', prefixIcon: Icon(Icons.search_rounded), isDense: true),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(tooltip: 'Import list', onPressed: () => importMembers(context, ref), icon: const Icon(Icons.upload_file_rounded)),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            for (final f in [('all', 'All ${all.length}'), ('pending', 'To verify ${count('pending')}'), ('missing', 'No Aadhaar ${count('missing')}'), ('verified', 'Verified ${count('verified')}')])
              ChoiceChip(label: Text(f.$2), selected: _f == f.$1, onSelected: (_) => setState(() => _f = f.$1)),
          ]),
          const SizedBox(height: 10),
          if (all.isEmpty)
            Empty(Icons.groups_rounded, 'No members yet',
                body: 'Add members one by one, or import a list of names and phone numbers.',
                action: OutlinedButton.icon(onPressed: () => importMembers(context, ref), icon: const Icon(Icons.upload_file_rounded), label: const Text('Import a list'))),
          ...list.map((x) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    onTap: () => memberDetail(context, ref, x),
                    leading: Avatar('${x['name']}', winner: wonIds.contains(x['id'])),
                    title: Text('${x['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('#${x['no']} · +91 ${x['phone']}${wonIds.contains(x['id']) ? ' · Won' : ''}'),
                    trailing: _kycPill('${x['kyc_status']}'),
                  ),
                ),
              )),
        ]),
      ),
    );
  }
}

Widget _kycPill(String st) => switch (st) {
      'verified' => const Pill('Verified', color: C.ok),
      'pending' => const Pill('Verify', color: C.warn),
      _ => const Pill('No Aadhaar', color: C.bad),
    };

Future<void> memberDetail(BuildContext context, WidgetRef ref, Map<String, dynamic> x) async {
  final c = ref.read(orgProvider);
  final p = c.s!.plan;
  final own = x['own'] == true;
  await sheet(context, (sc) {
    Widget row(String k, String? v, {Color? color}) => v == null || v.isEmpty || v == 'null'
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              SizedBox(width: 110, child: Text(k, style: const TextStyle(color: C.muted))),
              Expanded(child: Text(v, style: TextStyle(fontWeight: FontWeight.w600, color: color))),
            ]),
          );
    final st = '${x['kyc_status']}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SheetHandle(),
      Row(children: [
        Avatar('${x['name']}', size: 52),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${x['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            Text('Member #${x['no']} · +91 ${x['phone']}', style: const TextStyle(color: C.muted)),
          ]),
        ),
        _kycPill(st),
      ]),
      const SizedBox(height: 12),
      if (!own)
        const Card(
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Text('Registered by another organiser — only they can change this person\'s details or Aadhaar.', style: TextStyle(color: C.muted, fontSize: 13)),
          ),
        ),
      if (st != 'missing')
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Aadhaar · ${x['kyc_method'] == 'qr' ? 'Secure QR' : 'Photos'}', style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              row('Number', '${x['kyc_masked']}'),
              row('Name on card', '${x['kyc_qr_name']}'),
              row('Date of birth', '${x['kyc_dob']}'),
              row('Gender', '${x['kyc_gender']}'),
              row('District', x['kyc_district'] == null ? null : '${x['kyc_district']}, ${x['kyc_state'] ?? ''}'),
              if (x['kyc_method'] == 'qr') ...[
                row('Name match', x['kyc_name_match'] == true ? 'Yes ✓' : 'No', color: x['kyc_name_match'] == true ? C.ok : C.warn),
                row('Mobile match', x['kyc_mobile_match'] == true ? 'Yes ✓' : (x['kyc_mobile_match'] == false ? 'No' : "Couldn't check"),
                    color: x['kyc_mobile_match'] == true ? C.ok : C.warn),
              ],
              if (own && ((x['kyc_photos'] as num?) ?? 0) > 0) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: () => _photos(sc, c.token, '${x['id']}'), icon: const Icon(Icons.image_rounded), label: const Text('View Aadhaar photos')),
              ],
              if (own && st == 'pending') ...[
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: C.bad),
                      onPressed: () async {
                        final ok = await guard(sc, () => c.setKyc('${x['id']}', 'missing'), ok: '${x['name']} will be asked to upload again');
                        if (ok != null && sc.mounted) Navigator.pop(sc);
                      },
                      child: const Text('Reject'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: C.ok),
                      onPressed: () async {
                        final ok = await guard(sc, () => c.setKyc('${x['id']}', 'verified'), ok: 'Aadhaar verified for ${x['name']}');
                        if (ok != null && sc.mounted) Navigator.pop(sc);
                      },
                      child: const Text('Verify'),
                    ),
                  ),
                ]),
              ],
            ]),
          ),
        ),
      const SizedBox(height: 10),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Payments', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (var m = 0; m < p.months; m++)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.isPaid('${x['id']}', m) ? C.ok.withValues(alpha: .12) : (m <= c.s!.curMonth ? C.bad.withValues(alpha: .08) : C.line.withValues(alpha: .5)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(p.monthName(m).split(' ').first, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.isPaid('${x['id']}', m) ? C.ok : C.muted)),
                ),
            ]),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: WaButton(label: 'WhatsApp', onPressed: () => openWhatsApp('${x['phone']}', 'Assalamu Alaikum ${x['name']},\n\n'))),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(sc);
              editMember(context, ref, x);
            },
            icon: const Icon(Icons.edit_rounded),
            label: const Text('Edit'),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      TextButton(
        style: TextButton.styleFrom(foregroundColor: C.bad),
        onPressed: () async {
          if (!await confirm(sc, 'Remove ${x['name']} from this chit?', yes: 'Remove', danger: true)) return;
          if (!sc.mounted) return;
          final ok = await guard(sc, () => c.act('chit_org_remove_member', {'p_id': x['id']}), ok: 'Removed from this chit');
          if (ok != null && sc.mounted) Navigator.pop(sc);
        },
        child: const Text('Remove from this chit'),
      ),
    ]);
  });
}

Future<void> _photos(BuildContext context, String token, String member) async {
  try {
    final r = await api.fn('kyc_photo_urls', {'token': token, 'member': member});
    final urls = (r['urls'] as List? ?? const []).cast<String>();
    if (!context.mounted) return;
    await showDialog(
      context: context,
      builder: (c) => Dialog(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            for (final u in urls) Padding(padding: const EdgeInsets.only(bottom: 10), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: InteractiveViewer(child: Image.network(u)))),
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close')),
          ]),
        ),
      ),
    );
  } catch (e) {
    if (context.mounted) toast(context, errText(e));
  }
}

Future<void> editMember(BuildContext context, WidgetRef ref, Map<String, dynamic>? x) async {
  final c = ref.read(orgProvider);
  final name = TextEditingController(text: x?['name'] as String? ?? '');
  final phone = TextEditingController(text: x?['phone'] as String? ?? '');
  final pin = TextEditingController(text: x == null ? Msg.randPin() : '');
  final own = x == null || x['own'] == true;
  var busy = false;
  await sheet(context, (sc) => StatefulBuilder(builder: (sc, set) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SheetHandle(),
          Text(x == null ? 'Add member' : 'Edit ${x['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          TextField(controller: name, enabled: own, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Full name')),
          const SizedBox(height: 12),
          TextField(
            controller: phone,
            enabled: own,
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
            decoration: const InputDecoration(labelText: 'Mobile number', prefixText: '+91 '),
          ),
          const SizedBox(height: 12),
          if (own)
            TextField(
              controller: pin,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              decoration: InputDecoration(
                labelText: x == null ? 'Login PIN' : 'New PIN (leave empty to keep)',
                helperText: x == null ? "If this number is already registered in another chit, they keep their own PIN." : null,
                helperMaxLines: 2,
                suffixIcon: IconButton(icon: const Icon(Icons.casino_rounded), tooltip: 'Random PIN', onPressed: () => pin.text = Msg.randPin()),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy || !own
                ? null
                : () async {
                    set(() => busy = true);
                    try {
                      final r = asMap(await c.act('chit_org_save_member', {
                        'p_id': x?['id'],
                        'p_name': name.text.trim(),
                        'p_phone': phone.text,
                        'p_pin': pin.text.isEmpty ? null : pin.text,
                      }));
                      if (!sc.mounted) return;
                      Navigator.pop(sc);
                      final pinSet = r['pin_set'] == true;
                      final existing = r['existing'] == true;
                      final nm = '${r['name'] ?? name.text.trim()}';
                      if (x == null || pinSet) {
                        sendLogins(context, c, [
                          {'name': nm, 'phone': phone.text, 'pin': pin.text, 'isNew': !existing || pinSet}
                        ]);
                      } else {
                        toast(context, 'Saved');
                      }
                    } catch (e) {
                      if (sc.mounted) toast(sc, errText(e));
                      set(() => busy = false);
                    }
                  },
            child: Text(busy ? 'Saving…' : 'Save'),
          ),
        ]);
      }));
}

Future<void> importMembers(BuildContext context, WidgetRef ref) async {
  final c = ref.read(orgProvider);
  final text = TextEditingController();
  await sheet(context, (sc) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SheetHandle(),
        const Text('Import members', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const Text(
          "Paste one member per line as Name, phone. Each gets their own random PIN, and you can WhatsApp everyone their login next. "
          "This replaces this chit's list and only works before the first draw. People already registered in another chit keep their PIN.",
          style: TextStyle(color: C.muted, fontSize: 13),
        ),
        const SizedBox(height: 12),
        TextField(controller: text, minLines: 6, maxLines: 14, decoration: const InputDecoration(hintText: 'Ghulam Nabi Bhat, 9906012345\nAbdul Rashid Mir, 7006012345')),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () async {
            final rows = <Map<String, dynamic>>[];
            for (final line in text.text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty)) {
              final parts = line.split(RegExp(r'[,;|\t]')).map((s) => s.trim()).toList();
              final ph = parts.firstWhere((p) => RegExp(r'^\+?[\d\s-]{10,}$').hasMatch(p), orElse: () => '').replaceAll(RegExp(r'\D'), '');
              final p10 = ph.length > 10 ? ph.substring(ph.length - 10) : ph;
              final pin = parts.firstWhere((p) => RegExp(r'^\d{4,6}$').hasMatch(p), orElse: () => '');
              if (parts.first.isNotEmpty && p10.length == 10) rows.add({'name': parts.first, 'phone': p10, 'pin': pin.isEmpty ? Msg.randPin() : pin});
            }
            if (rows.isEmpty) return toast(sc, 'Nothing to import — check the format');
            if (c.members.isNotEmpty &&
                !await confirm(sc, 'Replace all ${c.members.length} members with ${rows.length}?',
                    body: 'Payments and Aadhaar records of the current list will be removed.', yes: 'Replace', danger: true)) {
              return;
            }
            try {
              final res = asList(await c.act('chit_org_import', {'p_rows': rows}));
              final isNew = {for (final r in res) '${r['phone']}': r['new'] == true};
              final added = rows.where((r) => isNew.containsKey(r['phone'])).map((r) => {...r, 'isNew': isNew[r['phone']]}).toList();
              if (!sc.mounted) return;
              Navigator.pop(sc);
              toast(context, '${added.length} members imported');
              sendLogins(context, c, added);
            } catch (e) {
              if (sc.mounted) toast(sc, errText(e));
            }
          },
          child: const Text('Replace member list'),
        ),
      ]));
}

/// WhatsApp each new member their login. PINs are shown only here.
Future<void> sendLogins(BuildContext context, OrgController c, List<Map<String, dynamic>> rows) async {
  final p = c.s!.plan;
  final sent = <int>{};
  await sheet(context, (sc) => StatefulBuilder(builder: (sc, set) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SheetHandle(),
          Text('Send login${rows.length == 1 ? '' : 's'} (${rows.length})', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('Tap Send to WhatsApp each person their app link and PIN. PINs are only shown now — send them before closing.', style: TextStyle(color: C.muted, fontSize: 13)),
          const SizedBox(height: 12),
          for (var i = 0; i < rows.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  leading: Avatar('${rows[i]['name']}'),
                  title: Text('${rows[i]['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('+91 ${rows[i]['phone']} · ${rows[i]['isNew'] == false ? 'already registered — uses their PIN' : 'PIN ${rows[i]['pin']}'}'),
                  trailing: sent.contains(i)
                      ? const Pill('Sent ✓', color: C.ok)
                      : WaButton(
                          small: true,
                          label: 'Send',
                          onPressed: () {
                            set(() => sent.add(i));
                            final r = rows[i];
                            openWhatsApp('${r['phone']}', r['isNew'] == false ? Msg.added(p, '${r['name']}') : Msg.login(p, '${r['name']}', '${r['phone']}', '${r['pin']}'));
                          }),
                ),
              ),
            ),
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: rows.where((r) => r['isNew'] != false).map((r) => '${r['name']}\t${r['phone']}\t${r['pin']}').join('\n')));
              if (sc.mounted) toast(sc, 'Copied — keep it private');
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copy all PINs'),
          ),
          const SizedBox(height: 8),
          FilledButton(onPressed: () => Navigator.pop(sc), child: const Text('Done')),
        ]);
      }));
}
