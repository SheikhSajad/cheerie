import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

enum Role { member, organiser }

/// Who is logged in on this device. One app serves both roles.
class SessionController extends ChangeNotifier {
  String? token;
  Role? role;
  bool ready = false;

  bool get loggedIn => token != null && role != null;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    token = p.getString('cheerie_token');
    final r = p.getString('cheerie_role');
    role = r == 'organiser' ? Role.organiser : r == 'member' ? Role.member : null;
    ready = true;
    notifyListeners();
  }

  Future<void> set(String t, Role r) async {
    token = t;
    role = r;
    final p = await SharedPreferences.getInstance();
    await p.setString('cheerie_token', t);
    await p.setString('cheerie_role', r.name);
    notifyListeners();
  }

  Future<void> logout({bool remote = true}) async {
    final t = token;
    token = null;
    role = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('cheerie_token');
    await p.remove('cheerie_role');
    await p.remove('cheerie_chit');
    notifyListeners();
    if (remote && t != null) {
      try {
        await api.rpc('chit_logout', {'p_token': t});
      } catch (_) {}
    }
  }
}

final sessionProvider = ChangeNotifierProvider<SessionController>((ref) => SessionController()..load());

/// Remembers the last opened chit per device.
class ChitPref {
  static Future<String?> get() async => (await SharedPreferences.getInstance()).getString('cheerie_chit');
  static Future<void> set(String id) async => (await SharedPreferences.getInstance()).setString('cheerie_chit', id);
}
