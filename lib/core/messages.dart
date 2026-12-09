import 'dart:math';

import 'config.dart';
import 'format.dart';
import 'plan.dart';

/// WhatsApp message templates. Kept in one place so tone stays consistent.
class Msg {
  static String randPin() => '${1000 + Random.secure().nextInt(9000)}';

  static String login(Plan p, String name, String phone, String pin) => 'Assalamu Alaikum ${firstName(name)} sahib,\n\n'
      "You've been added to *${p.name}*. Get the Kitty app or open:\n${AppConfig.webUrl}\n\n"
      'Choose "I\'m a member" and log in with:\n+91 $phone\nPIN: *$pin*\n\n'
      'Scan your Aadhaar QR once to complete registration. Live draws on the ${p.dates.map(ord).join(' & ')} at ${fmtTime(p.evDate(0))} are shown in the app.';

  static String added(Plan p, String name) => 'Assalamu Alaikum ${firstName(name)} sahib,\n\n'
      "You've been added to *${p.name}* (${inr(p.monthly)}/month, ${p.months} months).\n\n"
      "It's now in your Kitty app — log in with your usual number and PIN:\n${AppConfig.webUrl}";

  static String due(ChitState s, String name) {
    final p = s.plan;
    final k = s.nextK;
    final d = k == null ? null : p.evDate(k);
    return 'Assalamu Alaikum ${firstName(name)} sahib,\n\n'
        '*${p.name}* — your contribution of *${inr(p.instalment)}*${p.appFee > 0 ? ' (incl. ${inr(p.appFee)} app fee)' : ''} for ${p.monthName(s.curMonth)} is pending.\n\n'
        'Next draw: ${d == null ? '—' : '${fmtDate(d)}, ${fmtTime(d)}'} (live in the app).\n'
        'Kindly pay before the draw. JazakAllah khair.';
  }

  static String draw(ChitState s) {
    final p = s.plan;
    final k = s.nextK!;
    final d = p.evDate(k);
    return '📢 *${p.name} — Live draw*\n\n'
        'Draw ${k + 1} of ${p.events} is on *${fmtDate(d)} at ${fmtTime(d)}*.\n'
        '${p.perDraw} member${p.perDraw == 1 ? '' : 's'} will each receive *${inr(p.payout(s.memberCount))}*.\n\n'
        'Watch it live in Kitty: ${AppConfig.webUrl}\n'
        'Monthly contribution: ${inr(p.monthly)} — please clear dues before the draw.';
  }

  static String kyc(String name) => 'Assalamu Alaikum ${firstName(name)} sahib, please open Kitty (${AppConfig.webUrl}) '
      'and scan your Aadhaar QR to complete registration. JazakAllah khair.';

  static String results(ChitState s, Map<String, dynamic> draw) {
    final p = s.plan;
    final k = (draw['k'] as num).toInt();
    final w = asList(draw['winners']).map((x) => '🏆 ${x['name']}').join('\n');
    return '🎉 *${p.name} — Draw ${k + 1} results*\n\n$w\n\nEach receives *${inr(p.payout(s.memberCount))}*. Congratulations!\n'
        'Watch the replay in Kitty: ${AppConfig.webUrl}';
  }
}
