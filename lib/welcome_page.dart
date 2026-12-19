import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'credit.dart';
import 'drawing_page.dart';
import 'main.dart';
import 'native.dart';

/// Halaman pembuka / masuk dengan ikon Cece Drawing.
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> with SingleTickerProviderStateMixin {
  late final AnimationController _ctl =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  final _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    Native.getPref('name').then((v) {
      if (v != null && mounted) setState(() => _name.text = v);
    });
  }

  @override
  void dispose() {
    _ctl.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _enter() async {
    final n = _name.text.trim();
    await Native.setPref('name', n);
    if (!mounted) return;
    await Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, __, ___) => DrawingPage(userName: n),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(a), child: child),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final landscape = size.width > size.height && size.width >= 640;
    final iconSize = landscape
        ? math.min(size.height * 0.62, 340.0)
        : math.min(size.width * 0.62, 320.0);

    final icon = AnimatedBuilder(
      animation: _ctl,
      builder: (ctx, child) {
        final t = _ctl.value * 2 * math.pi;
        return Transform.translate(
          offset: Offset(0, math.sin(t) * 8),
          child: Transform.rotate(angle: math.sin(t) * 0.025, child: child),
        );
      },
      child: Container(
        width: iconSize,
        height: iconSize,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(iconSize * 0.18),
          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 24, offset: Offset(0, 10))],
        ),
        child: Image.asset('assets/icon.png'),
      ),
    );

    final form = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Ayo menggambar & berkreasi!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              shadows: [Shadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 2))],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8))],
            ),
            child: Column(
              children: [
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => _enter(),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.face_retouching_natural, color: kPink),
                    hintText: 'Nama kamu',
                    filled: true,
                    fillColor: const Color(0xFFFFF0F7),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 58,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [kPink, kPurple]),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: TextButton.icon(
                      onPressed: _enter,
                      icon: const Icon(Icons.brush_rounded, color: Colors.white, size: 26),
                      label: const Text('MASUK',
                          style: TextStyle(
                              color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 2)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text('Untuk kreator cilik umur 10 tahun ke atas',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        ],
      ),
    );

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF39B6FF), Color(0xFF7A5CFF), Color(0xFFFF4F9A)],
          ),
        ),
        child: Stack(
          children: [
            ..._floaters(size),
            SafeArea(
              child: Column(children: [
                Expanded(
                  child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: landscape
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [icon, const SizedBox(width: 48), Flexible(child: form)],
                        )
                      : Column(children: [icon, const SizedBox(height: 26), form]),
                ),
                  ),
                ),
                const CreditRibbon(),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _floaters(Size size) {
    const items = ['🎨', '✏️', '🌈', '⭐', '🖍️', '✨', '💖', '🫰', '🦄', '🌸'];
    final rnd = math.Random(7);
    return [
      for (var i = 0; i < items.length; i++)
        Builder(builder: (ctx) {
          final x = rnd.nextDouble() * (size.width - 50);
          final y = rnd.nextDouble() * (size.height - 50);
          final phase = rnd.nextDouble();
          return Positioned(
            left: x,
            top: y,
            child: AnimatedBuilder(
              animation: _ctl,
              builder: (c, child) {
                final t = (_ctl.value + phase) * 2 * math.pi;
                return Transform.translate(
                  offset: Offset(math.cos(t) * 10, math.sin(t) * 14),
                  child: Transform.rotate(angle: math.sin(t) * 0.3, child: child),
                );
              },
              child: Opacity(opacity: 0.55, child: Text(items[i], style: const TextStyle(fontSize: 34))),
            ),
          );
        }),
    ];
  }
}
