import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'member_login_screen.dart';
import 'org_login_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: C.gradient),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(children: [
                  const Spacer(),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Image.asset('assets/icon/icon.png', width: 112, height: 112),
                  ),
                  const SizedBox(height: 20),
                  const Text('Cheerie', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w800, letterSpacing: -.5)),
                  const SizedBox(height: 8),
                  Text('Your chit fund — draws, payments and reminders in one place.',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: .85), fontSize: 15)),
                  const Spacer(),
                  _RoleCard(
                    icon: Icons.person_rounded,
                    title: "I'm a member",
                    body: 'Log in with your phone number and PIN',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MemberLoginScreen())),
                  ),
                  const SizedBox(height: 12),
                  _RoleCard(
                    icon: Icons.groups_rounded,
                    title: "I'm an organiser",
                    body: 'Run chits, members and live draws',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrgLoginScreen())),
                  ),
                  const SizedBox(height: 24),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.icon, required this.title, required this.body, required this.onTap});
  final IconData icon;
  final String title, body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: C.violet.withValues(alpha: .1), borderRadius: BorderRadius.circular(14)),
                child: Icon(icon, color: C.violet),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 2),
                  Text(body, style: const TextStyle(color: C.muted, fontSize: 13)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: C.muted),
            ]),
          ),
        ),
      );
}
