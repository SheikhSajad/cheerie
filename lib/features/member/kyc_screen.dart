import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/errors.dart';
import '../../core/session.dart';
import '../../widgets/common.dart';
import 'member_controller.dart';

/// Aadhaar is required before a member can use the app. Preferred path: scan
/// the Aadhaar Secure QR — the server checks UIDAI's digital signature and
/// matches the name and mobile. Fallback: photos for the organiser to check.
class KycScreen extends ConsumerStatefulWidget {
  const KycScreen({super.key});
  @override
  ConsumerState<KycScreen> createState() => _S();
}

enum _Mode { intro, scan, result, photos }

class _S extends ConsumerState<KycScreen> {
  _Mode _mode = _Mode.intro;
  String? _qr;
  Map<String, dynamic>? _res;
  String? _err;
  bool _busy = false;
  bool _consent = false;

  // photo path
  XFile? _front, _back;
  final _last4 = TextEditingController();

  String get _token => ref.read(memberProvider).token;

  MobileScannerController? _cam;
  MobileScannerController get _camera =>
      _cam ??= MobileScannerController(formats: const [BarcodeFormat.qrCode], detectionSpeed: DetectionSpeed.noDuplicates);

  void _closeCamera() {
    _cam?.dispose();
    _cam = null;
  }

  @override
  void dispose() {
    _closeCamera();
    _last4.dispose();
    super.dispose();
  }

  Future<void> _gotQr(String text) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final r = await api.fn('kyc_qr', {'token': _token, 'qr': text});
      _closeCamera();
      setState(() {
        _qr = text;
        _res = r;
        _mode = _Mode.result;
      });
    } catch (e) {
      _closeCamera();
      setState(() {
        _err = errText(e);
        _mode = _Mode.intro;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scanImage() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (f == null) return;
    final ctl = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
    try {
      final cap = await ctl.analyzeImage(f.path);
      final v = cap?.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
      if (v == null) {
        setState(() => _err = "Couldn't find a QR code in that picture. Try a clearer one, or scan with the camera.");
      } else {
        await _gotQr(v);
      }
    } catch (_) {
      setState(() => _err = "Couldn't read that picture. Try scanning with the camera.");
    } finally {
      ctl.dispose();
    }
  }

  Future<void> _confirmQr() async {
    if (!_consent) return toast(context, 'Please tick the confirmation box');
    setState(() => _busy = true);
    try {
      final r = await api.fn('kyc_qr', {'token': _token, 'qr': _qr, 'confirm': true});
      if (mounted) toast(context, r['saved'] == 'verified' ? '✓ Aadhaar verified — welcome!' : 'Submitted — the organiser will confirm');
      await ref.read(memberProvider).refresh();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String> _dataUrl(XFile f) async {
    final bytes = await f.readAsBytes();
    var mime = f.mimeType ?? '';
    if (!mime.startsWith('image/')) {
      final n = f.name.toLowerCase();
      mime = n.endsWith('.png') ? 'image/png' : (n.endsWith('.webp') ? 'image/webp' : 'image/jpeg');
    }
    return 'data:$mime;base64,${base64Encode(bytes)}';
  }

  Future<void> _pick(bool front) async {
    final src = kIsWeb
        ? ImageSource.gallery
        : await showModalBottomSheet<ImageSource>(
            context: context,
            builder: (c) => SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                ListTile(leading: const Icon(Icons.photo_camera_rounded), title: const Text('Take a photo'), onTap: () => Navigator.pop(c, ImageSource.camera)),
                ListTile(leading: const Icon(Icons.photo_library_rounded), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
              ]),
            ),
          );
    if (src == null) return;
    final f = await ImagePicker().pickImage(source: src, maxWidth: 1800, imageQuality: 80);
    if (f != null) setState(() => front ? _front = f : _back = f);
  }

  Future<void> _submitPhotos() async {
    if (_front == null || _back == null) return toast(context, 'Add both sides of your Aadhaar');
    if (!RegExp(r'^\d{4}$').hasMatch(_last4.text)) return toast(context, 'Enter the last 4 digits of your Aadhaar number');
    if (!_consent) return toast(context, 'Please tick the confirmation box');
    setState(() => _busy = true);
    try {
      await api.fn('kyc_photos', {
        'token': _token,
        'masked': 'XXXX XXXX ${_last4.text}',
        'front': await _dataUrl(_front!),
        'back': await _dataUrl(_back!),
      });
      if (mounted) toast(context, 'Aadhaar submitted ✓ — the organiser will verify it');
      await ref.read(memberProvider).refresh();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(memberProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify your Aadhaar'),
        leading: _mode == _Mode.intro
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => setState(() {
                  _closeCamera();
                  _mode = _Mode.intro;
                  _consent = false;
                })),
        actions: [
          TextButton(onPressed: () => ref.read(sessionProvider).logout(), child: const Text('Log out')),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: switch (_mode) {
            _Mode.intro => _intro(c),
            _Mode.scan => _scanner(),
            _Mode.result => _result(),
            _Mode.photos => _photos(),
          },
        ),
      ),
    );
  }

  Widget _intro(MemberController c) => ListView(padding: const EdgeInsets.all(20), children: [
        Text('Hi ${c.me['name']}, before you join ${c.s!.plan.name} we need to verify your Aadhaar. It takes under a minute.',
            style: const TextStyle(fontSize: 15)),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.qr_code_scanner_rounded, color: C.violet),
                SizedBox(width: 10),
                Expanded(child: Text('Scan the Aadhaar QR (instant)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                Pill('Best', color: C.ok),
              ]),
              const SizedBox(height: 8),
              const Text("Scan the large QR on your Aadhaar card, e-Aadhaar PDF or the mAadhaar app. We check UIDAI's digital signature — your full Aadhaar number is never stored.",
                  style: TextStyle(color: C.muted, fontSize: 13)),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _busy ? null : () => setState(() => _mode = _Mode.scan),
                icon: const Icon(Icons.photo_camera_rounded),
                label: Text(_busy ? 'Checking…' : 'Scan with camera'),
              ),
              if (!kIsWeb) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: _busy ? null : _scanImage, icon: const Icon(Icons.image_rounded), label: const Text('Pick a screenshot of the QR')),
              ],
            ]),
          ),
        ),
        if (_err != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_err!, style: const TextStyle(color: C.bad))),
        const SizedBox(height: 12),
        TextButton(onPressed: () => setState(() => _mode = _Mode.photos), child: const Text("QR not working? Upload photos instead")),
      ]);

  Widget _scanner() => Column(children: [
        Expanded(
          child: Stack(children: [
            MobileScanner(
              controller: _camera,
              onDetect: (cap) {
                final v = cap.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
                if (v != null && !_busy) _gotQr(v);
              },
              errorBuilder: (ctx, e, _) => Empty(Icons.no_photography_rounded, 'Camera not available',
                  body: 'Allow camera access in settings, or upload photos instead.',
                  action: OutlinedButton(onPressed: () => setState(() {
                        _closeCamera();
                        _mode = _Mode.photos;
                      }), child: const Text('Upload photos'))),
            ),
            Center(
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 3), borderRadius: BorderRadius.circular(24)),
              ),
            ),
            if (_busy) const ColoredBox(color: Colors.black45, child: Loading()),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Hold the Aadhaar QR inside the frame. Good light helps — it is a dense code.', textAlign: TextAlign.center, style: TextStyle(color: C.muted)),
        ),
      ]);

  Widget _result() {
    final r = _res!;
    final f = Map<String, dynamic>.from((r['f'] as Map?) ?? {});
    final genuine = r['genuine'] == true;
    Widget row(String k, String v, {Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            SizedBox(width: 110, child: Text(k, style: const TextStyle(color: C.muted))),
            Expanded(child: Text(v, style: TextStyle(fontWeight: FontWeight.w700, color: color))),
          ]),
        );
    final mobile = r['mobile'];
    return ListView(padding: const EdgeInsets.all(20), children: [
      Card(
        color: genuine ? const Color(0xFFE9F8F1) : const Color(0xFFFDECEC),
        child: ListTile(
          leading: Icon(genuine ? Icons.verified_rounded : Icons.gpp_bad_rounded, color: genuine ? C.ok : C.bad),
          title: Text(genuine ? 'Genuine Aadhaar — signed by UIDAI' : "This QR's signature could not be verified",
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            row('Name', '${f['name'] ?? '-'}'),
            row('Date of birth', '${f['dob'] ?? '-'}'),
            row('Gender', '${f['gender'] ?? '-'}'),
            row('District', '${f['district'] ?? '-'}, ${f['state'] ?? ''}'),
            row('Aadhaar', 'XXXX XXXX ${r['last4'] ?? '----'}'),
            row('Name match', r['name'] == true ? 'Matches ✓' : 'Different from your registered name', color: r['name'] == true ? C.ok : C.warn),
            row('Mobile', mobile == true ? 'Matches ✓' : (mobile == false ? 'Different mobile linked' : "Can't check"),
                color: mobile == true ? C.ok : (mobile == false ? C.warn : C.muted)),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      if (genuine) ...[
        CheckboxListTile(
          value: _consent,
          onChanged: (v) => setState(() => _consent = v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('This is my Aadhaar and I agree to share these details with my chit organiser.', style: TextStyle(fontSize: 14)),
        ),
        const SizedBox(height: 8),
        FilledButton(onPressed: _busy ? null : _confirmQr, child: Text(_busy ? 'Submitting…' : 'Confirm and continue')),
      ],
      const SizedBox(height: 8),
      OutlinedButton(
          onPressed: () => setState(() {
                _res = null;
                _mode = _Mode.scan;
              }),
          child: const Text('Scan again')),
    ]);
  }

  Widget _photos() {
    Widget side(String label, XFile? f, bool front) => Expanded(
          child: InkWell(
            onTap: () => _pick(front),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              height: 120,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: f == null ? C.line : C.ok, width: f == null ? 1 : 2)),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(f == null ? Icons.add_a_photo_rounded : Icons.check_circle_rounded, color: f == null ? C.violet : C.ok, size: 32),
                  const SizedBox(height: 6),
                  Text(f == null ? label : '$label ✓', style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),
        );
    return ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Add clear photos of both sides of your Aadhaar. Your organiser checks them and verifies you.', style: TextStyle(color: C.muted)),
      const SizedBox(height: 16),
      Row(children: [side('Front', _front, true), const SizedBox(width: 12), side('Back', _back, false)]),
      const SizedBox(height: 16),
      TextField(
        controller: _last4,
        keyboardType: TextInputType.number,
        maxLength: 4,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(labelText: 'Last 4 digits of Aadhaar', counterText: ''),
      ),
      const SizedBox(height: 8),
      CheckboxListTile(
        value: _consent,
        onChanged: (v) => setState(() => _consent = v ?? false),
        controlAffinity: ListTileControlAffinity.leading,
        title: const Text('This is my Aadhaar and I agree to share it with my chit organiser.', style: TextStyle(fontSize: 14)),
      ),
      const SizedBox(height: 8),
      FilledButton(onPressed: _busy ? null : _submitPhotos, child: Text(_busy ? 'Uploading…' : 'Submit')),
    ]);
  }
}
