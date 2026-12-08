import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../app/theme.dart';
import '../../widgets/common.dart';
import 'kyc_screen.dart';
import 'member_controller.dart';
import 'member_home.dart';
import 'member_live.dart';
import 'member_payments.dart';
import 'member_profile.dart';
import 'member_results.dart';

class MemberShell extends ConsumerStatefulWidget {
  const MemberShell({super.key});
  @override
  ConsumerState<MemberShell> createState() => _S();
}

class _S extends ConsumerState<MemberShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(memberProvider);
    if (c.s == null) {
      return Scaffold(body: c.error != null ? ErrorRetry(c.error!, c.refresh) : const Loading());
    }
    if (c.kycStatus == 'missing') return const KycScreen();

    final pages = [
      MemberHome(onTab: (i) => setState(() => _tab = i)),
      const MemberLive(),
      const MemberPayments(),
      const MemberResults(),
      const MemberProfile(),
    ];
    return Scaffold(
      body: Stack(children: [
        IndexedStack(index: _tab, children: pages),
        // Remote audio output — must stay in the tree for the web build.
        if (c.listener != null)
          Positioned(left: 0, top: 0, width: 1, height: 1, child: RTCVideoView(c.listener!.renderer)),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
          NavigationDestination(
            icon: Badge(isLabelVisible: c.s!.isLive, backgroundColor: C.bad, label: const Text('LIVE'), child: const Icon(Icons.celebration_outlined)),
            selectedIcon: const Icon(Icons.celebration_rounded),
            label: 'Live draw',
          ),
          const NavigationDestination(icon: Icon(Icons.payments_outlined), selectedIcon: Icon(Icons.payments_rounded), label: 'Payments'),
          const NavigationDestination(icon: Icon(Icons.emoji_events_outlined), selectedIcon: Icon(Icons.emoji_events_rounded), label: 'Results'),
          const NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Me'),
        ],
      ),
    );
  }
}
