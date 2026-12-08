import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/plan.dart';
import '../../widgets/common.dart';
import 'org_controller.dart';

/// Create a new chit (plan == null) or edit the open chit's plan.
class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key, this.plan});
  final Plan? plan;
  @override
  ConsumerState<PlanScreen> createState() => _S();
}

class _S extends ConsumerState<PlanScreen> {
  late final _name = TextEditingController(text: widget.plan?.name ?? '');
  late final _monthly = TextEditingController(text: '${widget.plan?.monthly ?? 5000}');
  late final _months = TextEditingController(text: '${widget.plan?.months ?? 12}');
  late final _dates = TextEditingController(text: (widget.plan?.dates ?? const [5, 20]).join(', '));
  late final _perDraw = TextEditingController(text: '${widget.plan?.perDraw ?? 2}');
  late final _upi = TextEditingController(text: widget.plan?.upiId ?? '');
  late final _wa = TextEditingController(text: widget.plan?.organiserWa ?? '');
  late TimeOfDay _time;
  late DateTime _start;
  bool _busy = false;

  bool get _editing => widget.plan != null;

  @override
  void initState() {
    super.initState();
    final t = (widget.plan?.drawTime ?? '17:00').split(':');
    _time = TimeOfDay(hour: int.parse(t[0]), minute: int.parse(t[1]));
    final now = DateTime.now();
    _start = widget.plan?.startMonth ?? DateTime(now.year, now.month + 1, 1);
  }

  Map<String, dynamic>? _collect() {
    final dates = _dates.text.split(RegExp(r'[,\s]+')).where((x) => x.isNotEmpty).map(int.tryParse).toList();
    if (_name.text.trim().isEmpty) return _no('Enter a name for the chit');
    if (dates.isEmpty || dates.any((d) => d == null || d < 1 || d > 28)) return _no('Enter draw dates between 1 and 28, like 5, 20');
    final sorted = dates.cast<int>().toSet().toList()..sort();
    return {
      'name': _name.text.trim(),
      'monthly': int.tryParse(_monthly.text) ?? 0,
      'months': int.tryParse(_months.text) ?? 0,
      'dates': sorted,
      'per_draw': int.tryParse(_perDraw.text) ?? 0,
      'draw_time': '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}',
      'start_month': '${_start.year}-${_start.month.toString().padLeft(2, '0')}-01',
      'upi_id': _upi.text.trim(),
      'organiser_wa': _wa.text.replaceAll(RegExp(r'\D'), ''),
    };
  }

  Map<String, dynamic>? _no(String m) {
    toast(context, m);
    return null;
  }

  Future<void> _save() async {
    final p = _collect();
    if (p == null) return;
    setState(() => _busy = true);
    final c = ref.read(orgProvider);
    final ok = await guard(context, () async {
      if (_editing) {
        await c.act('chit_org_save_plan', {'p': p});
      } else {
        await c.createChit(p);
      }
      return true;
    }, ok: _editing ? 'Saved' : 'Chit created — now add members');
    if (mounted) setState(() => _busy = false);
    if (ok == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final monthly = int.tryParse(_monthly.text) ?? 0;
    final per = int.tryParse(_perDraw.text) ?? 1;
    final nd = _dates.text.split(RegExp(r'[,\s]+')).where((x) => x.isNotEmpty).length;
    final members = (int.tryParse(_months.text) ?? 0) * nd * per;
    final payout = nd * per == 0 ? 0 : monthly * members / (nd * per);
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Chit plan' : 'New chit')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Chit name', hintText: 'e.g. Friends Chit 2027')),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextField(controller: _monthly, keyboardType: TextInputType.number, inputFormatters: digits, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Monthly (₹)'))),
              const SizedBox(width: 12),
              Expanded(child: TextField(controller: _months, keyboardType: TextInputType.number, inputFormatters: digits, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Months'))),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextField(controller: _dates, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Draw dates', hintText: '5, 20'))),
              const SizedBox(width: 12),
              Expanded(child: TextField(controller: _perDraw, keyboardType: TextInputType.number, inputFormatters: digits, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Winners per draw'))),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final t = await showTimePicker(context: context, initialTime: _time);
                    if (t != null) setState(() => _time = t);
                  },
                  icon: const Icon(Icons.schedule_rounded),
                  label: Text('Draw time ${_time.format(context)}'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(context: context, initialDate: _start, firstDate: DateTime(2020), lastDate: DateTime(2040), helpText: 'Pick any day in the first month');
                    if (d != null) setState(() => _start = DateTime(d.year, d.month, 1));
                  },
                  icon: const Icon(Icons.calendar_month_rounded),
                  label: Text('From ${monthNames[_start.month - 1]} ${_start.year}'),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TextField(controller: _upi, decoration: const InputDecoration(labelText: 'UPI ID for payments (optional)', hintText: 'name@bank')),
            const SizedBox(height: 12),
            TextField(controller: _wa, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Your WhatsApp number (optional)', prefixText: '+91 ')),
            const SizedBox(height: 16),
            Card(
              color: C.violet.withValues(alpha: .06),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'For everyone to win once, this plan needs $members members.\n'
                  'Each winner then receives ${inr(payout)} (${inr(monthly)} × $members ÷ ${nd * per} winners a month).',
                  style: const TextStyle(height: 1.5),
                ),
              ),
            ),
            if (_editing) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Once draws start, the dates, winners per draw and first month are locked.', style: TextStyle(color: C.muted, fontSize: 13))),
            const SizedBox(height: 16),
            FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : (_editing ? 'Save plan' : 'Create chit'))),
          ]),
        ),
      ),
    );
  }
}
