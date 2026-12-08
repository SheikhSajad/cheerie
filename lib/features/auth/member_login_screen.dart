import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/errors.dart';
import '../../core/session.dart';

class MemberLoginScreen extends ConsumerStatefulWidget {
  const MemberLoginScreen({super.key});
  @override
  ConsumerState<MemberLoginScreen> createState() => _S();
}

class _S extends ConsumerState<MemberLoginScreen> {
  final _phone = TextEditingController();
  final _pin = TextEditingController();
  bool _busy = false;
  String? _err;

  Future<void> _go() async {
    final phone = _phone.text.replaceAll(RegExp(r'\D'), '');
    final p10 = phone.length > 10 ? phone.substring(phone.length - 10) : phone;
    if (p10.length != 10) return setState(() => _err = ApiException('BAD_PHONE').message);
    if (!RegExp(r'^\d{4,6}$').hasMatch(_pin.text)) return setState(() => _err = ApiException('BAD_PIN_FORMAT').message);
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final r = await api.rpc('chit_member_login', {'p_phone': p10, 'p_pin': _pin.text});
      await ref.read(sessionProvider).set(r['token'] as String, Role.member);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      setState(() => _err = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Member login')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: ListView(padding: const EdgeInsets.all(20), children: [
            const Text('Use the phone number your organiser registered and the PIN they sent you.', style: TextStyle(color: C.muted)),
            const SizedBox(height: 20),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumber],
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d+ ]'))],
              decoration: const InputDecoration(labelText: 'Mobile number', prefixText: '+91 '),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pin,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'PIN', counterText: ''),
              onSubmitted: (_) => _go(),
            ),
            if (_err != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_err!, style: const TextStyle(color: C.bad))),
            const SizedBox(height: 20),
            FilledButton(onPressed: _busy ? null : _go, child: Text(_busy ? 'Logging in…' : 'Log in')),
            const SizedBox(height: 16),
            const Text('Forgot your PIN? Ask your organiser to set a new one.', textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 13)),
          ]),
        ),
      ),
    );
  }
}
