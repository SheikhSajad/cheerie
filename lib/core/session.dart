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
    token = p.getString('kitty_token');
    final r = p.getString('kitty_role');
    role = r == 'organiser' ? Role.organiser : r == 'member' ? Role.member : null;
    ready = true;
    notifyListeners();
  }

  Future<void> set(String t, Role r) async {
    token = t;
    role = r;
    final p = await SharedPreferences.getInstance();
    await p.setString('kitty_token', t);
    await p.setString('kitty_role', r.name);
    notifyListeners();
  }

  Future<void> logout({bool remote = true}) async {
    final t = token;
    token = null;
    role = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('kitty_token');
    await p.remove('kitty_role');
    await p.remove('kitty_chit');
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
  static Future<String?> get() async => (await SharedPreferences.getInstance()).getString('kitty_chit');
  static Future<void> set(String id) async => (await SharedPreferences.getInstance()).setString('kitty_chit', id);
}
