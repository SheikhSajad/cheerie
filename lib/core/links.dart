import 'package:url_launcher/url_launcher.dart';

String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

Future<void> openWhatsApp(String? phone, String text) async {
  final p = phone == null ? '' : _digits(phone);
  final to = p.isEmpty ? '' : (p.length == 10 ? '91$p' : p);
  final uri = Uri.parse('https://wa.me/$to?text=${Uri.encodeComponent(text)}');
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

Future<bool> openUpi({required String upiId, required String payee, required int amount, required String note}) async {
  final uri = Uri.parse('upi://pay?pa=${Uri.encodeComponent(upiId)}&pn=${Uri.encodeComponent(payee)}&am=$amount&cu=INR&tn=${Uri.encodeComponent(note)}');
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

Future<void> openUrl(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
