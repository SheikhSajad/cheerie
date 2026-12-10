import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/links.dart';
import '../../core/plan.dart';
import '../../widgets/common.dart';
import 'org_controller.dart';

/// SBNApps only: everyone on Kitty — members, organisers and workspaces across all chit groups.
class AdminPeopleScreen extends ConsumerStatefulWidget {
  const AdminPeopleScreen({super.key});
  @override
  ConsumerState<AdminPeopleScreen> createState() => _S();
}

class _S extends ConsumerState<AdminPeopleScreen> {
  Map<String, dynamic>? _d;
  Object? _err;
  String _q = '';
  String _kyc = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await ref.read(orgProvider).ws('chit_admin_people'));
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

  bool _match(Map<String, dynamic> x, List<String> fields) {
    if (_q.isEmpty) return true;
    final q = _q.toLowerCase();
    return fields.any((f) => '${x[f] ?? ''}'.toLowerCase().contains(q));
  }

  String _ago(dynamic iso) {
    if (iso == null) return 'never';
    final d = DateTime.now().difference(DateTime.parse('$iso').toLocal());
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    if (d.inDays < 30) return '${d.inDays}d ago';
    return fmtDate(DateTime.parse('$iso').toLocal());
  }

  Widget _search(String hint) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: TextField(
          onChanged: (v) => setState(() => _q = v.trim()),
          decoration: InputDecoration(hintText: hint, prefixIcon: const Icon(Icons.search_rounded), isDense: true),
        ),
      );

  Widget _members() {
    final all = asList(_d!['members']);
    int n(String s) => all.where((x) => x['kyc_status'] == s).length;
    final list = all.where((x) => (_kyc == 'all' || x['kyc_status'] == _kyc) && _match(x, ['name', 'phone', 'home'])).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        _search('Search name, phone or group'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Wrap(spacing: 8, runSpacing: 4, children: [
            for (final f in [('all', 'All ${all.length}'), ('verified', 'Verified ${n('verified')}'), ('pending', 'To verify ${n('pending')}'), ('missing', 'No Aadhaar ${n('missing')}')])
              ChoiceChip(label: Text(f.$2), selected: _kyc == f.$1, onSelected: (_) => setState(() => _kyc = f.$1)),
          ]),
        ),
        if (list.isEmpty) const Empty(Icons.person_search_rounded, 'No members match'),
        ...list.map((x) {
          final chits = asList(x['chits']);
          final st = '${x['kyc_status']}';
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Card(
              child: ExpansionTile(
                shape: const Border(),
                leading: Avatar('${x['name']}', winner: x['won'] == true),
                title: Text('${x['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('+91 ${x['phone']} · ${chits.length} chit${chits.length == 1 ? '' : 's'} · seen ${_ago(x['last_seen'])}'),
                trailing: Pill(st == 'verified' ? 'Verified' : (st == 'pending' ? 'To verify' : 'No Aadhaar'),
                    color: st == 'verified' ? C.ok : (st == 'pending' ? C.warn : C.bad)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Registered by ${x['home'] ?? '—'} · joined ${fmtDate(DateTime.parse('${x['created_at']}').toLocal())}', style: const TextStyle(color: C.muted, fontSize: 13)),
                  if (x['locked'] == true) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Locked out after wrong PINs (15 min)', style: TextStyle(color: C.bad, fontSize: 13))),
                  const SizedBox(height: 6),
                  ...chits.map((c) => Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('• ${c['chit']} (${c['team']}) · #${c['no']}', style: const TextStyle(fontSize: 13)),
                      )),
                  const SizedBox(height: 8),
                  Row(children: [
                    WaButton(small: true, label: 'WhatsApp', onPressed: () => openWhatsApp('${x['phone']}', 'Assalamu Alaikum ${firstName('${x['name']}')},\n\n')),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: '${x['phone']}'));
                        toast(context, 'Number copied');
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Copy number'),
                    ),
                  ]),
                ],
              ),
            ),
          );
        }),
      ]),
    );
  }

  Widget _organisers() {
    final list = asList(_d!['organisers']).where((x) => _match(x, ['name', 'login', 'team'])).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        _search('Search name, email or group'),
        if (list.isEmpty) const Empty(Icons.person_search_rounded, 'No organisers match'),
        ...list.map((o) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Card(
                child: ListTile(
                  leading: Avatar('${o['name']}'),
                  title: Text('${o['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${o['login']}\n${o['team']} · joined ${fmtDate(DateTime.parse('${o['created_at']}').toLocal())} · seen ${_ago(o['last_seen'])}'),
                  isThreeLine: true,
                  trailing: Pill(o['role'] == 'owner' ? 'Owner' : 'Organiser', color: o['role'] == 'owner' ? C.violet : C.muted),
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: '${o['login']}'));
                    toast(context, 'Email copied');
                  },
                ),
              ),
            )),
      ]),
    );
  }

  Widget _workspaces() {
    final list = asList(_d!['workspaces']).where((x) => _match(x, ['name'])).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        _search('Search group'),
        ...list.map((w) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Card(
                child: ListTile(
                  leading: const Icon(Icons.business_rounded, color: C.violet),
                  title: Text('${w['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${w['chits']} chits · ${w['members']} members · ${w['organisers']} organiser${w['organisers'] == 1 ? '' : 's'}\n'
                      'Since ${fmtDate(DateTime.parse('${w['created_at']}').toLocal())}'),
                  isThreeLine: true,
                ),
              ),
            )),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Everyone on Kitty'),
          actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded), tooltip: 'Refresh')],
          bottom: TabBar(
            onTap: (_) => setState(() => _q = ''),
            tabs: [
              Tab(text: 'Members${d == null ? '' : ' ${asList(d['members']).length}'}'),
              Tab(text: 'Organisers${d == null ? '' : ' ${asList(d['organisers']).length}'}'),
              Tab(text: 'Groups${d == null ? '' : ' ${asList(d['workspaces']).length}'}'),
            ],
          ),
        ),
        body: _err != null
            ? ErrorRetry(_err!, _load)
            : d == null
                ? const Loading()
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: TabBarView(children: [_members(), _organisers(), _workspaces()]),
                    ),
                  ),
      ),
    );
  }
}
