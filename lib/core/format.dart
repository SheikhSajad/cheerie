import 'package:intl/intl.dart';

final _inr = NumberFormat.decimalPattern('en_IN');
String inr(num n) => '₹${_inr.format(n.round())}';

const monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String ord(int n) {
  if (n % 100 >= 11 && n % 100 <= 13) return '${n}th';
  switch (n % 10) {
    case 1:
      return '${n}st';
    case 2:
      return '${n}nd';
    case 3:
      return '${n}rd';
    default:
      return '${n}th';
  }
}

String fmtDate(DateTime d) => '${d.day} ${monthNames[d.month - 1]} ${d.year}';
String fmtTime(DateTime d) => DateFormat('h:mm a').format(d);
String initials(String name) =>
    name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join();
String firstName(String name) => name.trim().split(RegExp(r'\s+')).first;

/// Server clock offset so every phone animates the live draw at the same moment.
class Clock {
  static int _offsetMs = 0;
  static void sync(String serverNow, DateTime sentAt, DateTime gotAt) {
    final mid = sentAt.millisecondsSinceEpoch + (gotAt.difference(sentAt).inMilliseconds ~/ 2);
    _offsetMs = DateTime.parse(serverNow).millisecondsSinceEpoch - mid;
  }

  static DateTime now() => DateTime.now().add(Duration(milliseconds: _offsetMs));
}
