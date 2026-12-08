import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/errors.dart';
import '../core/format.dart';

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

/// Runs [f]; on failure shows the friendly error. Returns null on failure.
Future<T?> guard<T>(BuildContext context, Future<T> Function() f, {String? ok}) async {
  try {
    final r = await f();
    if (ok != null && context.mounted) toast(context, ok);
    return r;
  } catch (e) {
    if (context.mounted) toast(context, errText(e));
    return null;
  }
}

Future<bool> confirm(BuildContext context, String title, {String? body, String yes = 'OK', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: C.bad, minimumSize: const Size(64, 40)) : FilledButton.styleFrom(minimumSize: const Size(64, 40)),
          onPressed: () => Navigator.pop(c, true),
          child: Text(yes),
        ),
      ],
    ),
  );
  return r ?? false;
}

Future<T?> sheet<T>(BuildContext context, Widget Function(BuildContext) builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: C.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), child: builder(c)),
      ),
    );

class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});
  @override
  Widget build(BuildContext context) => Center(
        child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: C.line, borderRadius: BorderRadius.circular(2))),
      );
}

class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, this.size = 40, this.winner = false});
  final String name;
  final double size;
  final bool winner;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: winner ? const LinearGradient(colors: [C.sunLight, C.sun]) : null,
          color: winner ? null : C.violet.withValues(alpha: .1),
        ),
        child: Text(initials(name), style: TextStyle(fontWeight: FontWeight.w800, fontSize: size * .36, color: winner ? C.ink : C.violet)),
      );
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color = C.violet});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
      );
}

class Section extends StatelessWidget {
  const Section(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
          if (trailing != null) trailing!,
        ]),
      );
}

/// The violet hero card used on both home screens.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(gradient: C.gradient, borderRadius: BorderRadius.circular(22)),
        child: DefaultTextStyle.merge(style: const TextStyle(color: Colors.white), child: child),
      );
}

class Stat extends StatelessWidget {
  const Stat(this.label, this.value, {super.key});
  final String label, value;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(color: C.muted, fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      );
}

class Empty extends StatelessWidget {
  const Empty(this.icon, this.title, {super.key, this.body, this.action});
  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(children: [
          Icon(icon, size: 48, color: C.violet.withValues(alpha: .5)),
          const SizedBox(height: 12),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          if (body != null) ...[const SizedBox(height: 6), Text(body!, textAlign: TextAlign.center, style: const TextStyle(color: C.muted))],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ]),
      );
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator());
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry(this.error, this.onRetry, {super.key});
  final Object error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Empty(Icons.wifi_off_rounded, errText(error), action: FilledButton(onPressed: onRetry, child: const Text('Try again')));
}

/// The draw drum: cycles names while spinning, shows the winner when it stops.
class Drum extends StatefulWidget {
  const Drum({super.key, required this.pool, required this.spinning, this.winner});
  final List<String> pool;
  final bool spinning;
  final String? winner;
  @override
  State<Drum> createState() => _DrumState();
}

class _DrumState extends State<Drum> {
  Timer? _t;
  int _i = Random().nextInt(1 << 16);

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant Drum old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.spinning && widget.pool.isNotEmpty) {
      _t ??= Timer.periodic(const Duration(milliseconds: 70), (_) => setState(() => _i++));
    } else {
      _t?.cancel();
      _t = null;
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spinning = widget.spinning && widget.pool.isNotEmpty;
    final text = spinning ? widget.pool[_i % widget.pool.length] : (widget.winner ?? 'Waiting for the draw…');
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      height: 96,
      width: double.infinity,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: spinning ? Colors.white.withValues(alpha: .12) : (widget.winner != null ? C.sun : Colors.white.withValues(alpha: .12)),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: spinning ? 24 : 26,
          fontWeight: FontWeight.w800,
          color: !spinning && widget.winner != null ? C.ink : Colors.white,
        ),
      ),
    );
  }
}

/// Rebuilds every [ms] milliseconds while mounted — for countdowns and spins.
class Ticker extends StatefulWidget {
  const Ticker({super.key, required this.builder, this.ms = 250});
  final WidgetBuilder builder;
  final int ms;
  @override
  State<Ticker> createState() => _TickerState();
}

class _TickerState extends State<Ticker> {
  late final Timer _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(Duration(milliseconds: widget.ms), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

String countdown(DateTime to) {
  final d = to.difference(Clock.now());
  if (d.isNegative) return 'now';
  if (d.inDays >= 1) return '${d.inDays}d ${d.inHours % 24}h';
  if (d.inHours >= 1) return '${d.inHours}h ${d.inMinutes % 60}m';
  return '${d.inMinutes}m ${(d.inSeconds % 60).toString().padLeft(2, '0')}s';
}

class WaButton extends StatelessWidget {
  const WaButton({super.key, required this.onPressed, this.label = 'WhatsApp', this.small = false});
  final VoidCallback onPressed;
  final String label;
  final bool small;
  @override
  Widget build(BuildContext context) => FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: C.wa, minimumSize: small ? const Size(40, 36) : const Size(48, 50), padding: small ? const EdgeInsets.symmetric(horizontal: 12) : null),
        onPressed: onPressed,
        icon: const Icon(Icons.chat_rounded, size: 18),
        label: Text(label),
      );
}
