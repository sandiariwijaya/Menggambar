import 'package:flutter/material.dart';

const List<Color> kPalette = [
  Color(0xFF000000),
  Color(0xFF555555),
  Color(0xFFAAAAAA),
  Color(0xFFFFFFFF),
  Color(0xFFFF3B30),
  Color(0xFFFF6B6B),
  Color(0xFFFF4F9A),
  Color(0xFFFF9EC7),
  Color(0xFFFF9500),
  Color(0xFFFFC233),
  Color(0xFFFFEB3B),
  Color(0xFFB7F34A),
  Color(0xFF34C759),
  Color(0xFF00A86B),
  Color(0xFF2DD4BF),
  Color(0xFF00C7FF),
  Color(0xFF2D9CFF),
  Color(0xFF1E40AF),
  Color(0xFF7A5CFF),
  Color(0xFFB16CFF),
  Color(0xFF8B5A2B),
  Color(0xFFD2A679),
  Color(0xFFFFDBB5),
  Color(0xFFF1C27D),
];

/// Pemilih warna HSV (kotak saturasi/kecerahan + batang warna + transparansi).
class HsvPicker extends StatefulWidget {
  const HsvPicker({super.key, required this.color, required this.onChanged, this.svHeight = 160});
  final Color color;
  final ValueChanged<Color> onChanged;
  final double svHeight;

  @override
  State<HsvPicker> createState() => _HsvPickerState();
}

class _HsvPickerState extends State<HsvPicker> {
  late HSVColor _hsv;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.color);
  }

  @override
  void didUpdateWidget(HsvPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.color.toARGB32() != _hsv.toColor().toARGB32()) {
      _hsv = HSVColor.fromColor(widget.color);
    }
  }

  void _set(HSVColor h) {
    setState(() => _hsv = h);
    widget.onChanged(h.toColor());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: widget.svHeight,
          child: LayoutBuilder(builder: (ctx, bc) {
            void upd(Offset p) {
              final s = (p.dx / bc.maxWidth).clamp(0.0, 1.0);
              final v = 1 - (p.dy / bc.maxHeight).clamp(0.0, 1.0);
              _set(_hsv.withSaturation(s).withValue(v));
            }

            return GestureDetector(
              onTapDown: (d) => upd(d.localPosition),
              onVerticalDragStart: (d) => upd(d.localPosition),
              onVerticalDragUpdate: (d) => upd(d.localPosition),
              onHorizontalDragStart: (d) => upd(d.localPosition),
              onHorizontalDragUpdate: (d) => upd(d.localPosition),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CustomPaint(
                  size: Size(bc.maxWidth, bc.maxHeight),
                  painter: _SvPainter(_hsv),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 28,
          child: LayoutBuilder(builder: (ctx, bc) {
            void upd(Offset p) {
              final hue = (p.dx / bc.maxWidth).clamp(0.0, 1.0) * 359.9;
              _set(_hsv.withHue(hue));
            }

            return GestureDetector(
              onTapDown: (d) => upd(d.localPosition),
              onHorizontalDragStart: (d) => upd(d.localPosition),
              onHorizontalDragUpdate: (d) => upd(d.localPosition),
              child: CustomPaint(
                size: Size(bc.maxWidth, bc.maxHeight),
                painter: _HuePainter(_hsv.hue),
              ),
            );
          }),
        ),
        Row(
          children: [
            const Icon(Icons.opacity, size: 20, color: Colors.black54),
            Expanded(
              child: Slider(
                value: _hsv.alpha.clamp(0.1, 1.0),
                min: 0.1,
                max: 1,
                onChanged: (a) => _set(_hsv.withAlpha(a)),
              ),
            ),
            Text('${(_hsv.alpha * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ],
    );
  }
}

class _SvPainter extends CustomPainter {
  _SvPainter(this.hsv);
  final HSVColor hsv;

  @override
  void paint(Canvas c, Size size) {
    final r = Offset.zero & size;
    c.drawRect(r, Paint()..color = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor());
    c.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(colors: [Colors.white, Colors.white.withValues(alpha: 0)])
              .createShader(r));
    c.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.black.withValues(alpha: 0), Colors.black],
          ).createShader(r));
    final p = Offset(hsv.saturation * size.width, (1 - hsv.value) * size.height);
    c.drawCircle(
        p,
        11,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.black38);
    c.drawCircle(
        p,
        9,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Colors.white);
  }

  @override
  bool shouldRepaint(_SvPainter old) => old.hsv != hsv;
}

class _HuePainter extends CustomPainter {
  _HuePainter(this.hue);
  final double hue;

  @override
  void paint(Canvas c, Size size) {
    final r = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(r, Radius.circular(size.height / 2));
    c.drawRRect(
        rr,
        Paint()
          ..shader = LinearGradient(colors: [
            for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h == 360 ? 359.9 : h.toDouble(), 1, 1).toColor()
          ]).createShader(r));
    final x = hue / 360 * size.width;
    final cy = size.height / 2;
    c.drawCircle(Offset(x, cy), cy + 1, Paint()..color = Colors.white);
    c.drawCircle(Offset(x, cy), cy - 3, Paint()..color = HSVColor.fromAHSV(1, hue, 1, 1).toColor());
  }

  @override
  bool shouldRepaint(_HuePainter old) => old.hue != hue;
}

Future<Color?> showColorDialog(BuildContext context, Color initial, List<Color> recent) {
  var chosen = initial;
  return showDialog<Color>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Pilih Warna', style: TextStyle(fontWeight: FontWeight.w800)),
      content: SizedBox(
        width: 320,
        child: StatefulBuilder(builder: (ctx, setS) {
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                HsvPicker(color: chosen, onChanged: (c) => setS(() => chosen = c)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in [...recent, ...kPalette])
                      GestureDetector(
                        onTap: () => setS(() => chosen = c),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.black26, width: 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  height: 36,
                  decoration: BoxDecoration(
                    color: chosen,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.black26),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(ctx, chosen), child: const Text('Pakai')),
      ],
    ),
  );
}
