import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/errors.dart';
import '../../core/session.dart';

class OrgLoginScreen extends ConsumerStatefulWidget {
  const OrgLoginScreen({super.key});
  @override
  ConsumerState<OrgLoginScreen> createState() => _S();
}

class _S extends ConsumerState<OrgLoginScreen> {
  bool _signup = false;
  final _name = TextEditingController();
  final _org = TextEditingController();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  bool _busy = false;
  String? _err;

  Future<void> _go() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final email = _email.text.trim().toLowerCase();
      final r = _signup
          ? await api.rpc('chit_org_signup', {'p_name': _name.text.trim(), 'p_org': _org.text.trim(), 'p_login': email, 'p_password': _pw.text})
          : await api.rpc('chit_org_login', {'p_login': email, 'p_password': _pw.text});
      await ref.read(sessionProvider).set(r['token'] as String, Role.organiser);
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
      appBar: AppBar(title: Text(_signup ? 'Create organiser account' : 'Organiser login')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: AutofillGroup(
            child: ListView(padding: const EdgeInsets.all(20), children: [
              Text(
                _signup
                    ? 'Free to start. You get your own private workspace — your chits and members are visible only to you and the organisers you add.'
                    : 'Log in to manage your chits, members and live draws.',
                style: const TextStyle(color: C.muted),
              ),
              const SizedBox(height: 20),
              if (_signup) ...[
                TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Your name')),
                const SizedBox(height: 12),
                TextField(controller: _org, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Chit group or business name')),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _pw,
                obscureText: true,
                autofillHints: [_signup ? AutofillHints.newPassword : AutofillHints.password],
                decoration: InputDecoration(labelText: 'Password', helperText: _signup ? 'At least 8 characters' : null),
                onSubmitted: (_) => _go(),
              ),
              if (_err != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_err!, style: const TextStyle(color: C.bad))),
              const SizedBox(height: 20),
              FilledButton(onPressed: _busy ? null : _go, child: Text(_busy ? 'Please wait…' : (_signup ? 'Create account' : 'Log in'))),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => setState(() {
                  _signup = !_signup;
                  _err = null;
                }),
                child: Text(_signup ? 'Already have an account? Log in' : 'New organiser? Create an account'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
