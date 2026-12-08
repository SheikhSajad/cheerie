import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/session.dart';
import '../features/auth/welcome_screen.dart';
import '../features/member/member_shell.dart';
import '../features/org/org_shell.dart';
import '../widgets/common.dart';

/// One app, two roles: shows the welcome screen, or the member or organiser
/// side, depending on who is logged in on this device.
class Root extends ConsumerWidget {
  const Root({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    if (!s.ready) return const Scaffold(body: Loading());
    if (!s.loggedIn) return const WelcomeScreen();
    return s.role == Role.organiser ? OrgShell(key: ValueKey(s.token)) : MemberShell(key: ValueKey(s.token));
  }
}
