import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'models.dart';

Color alphaMul(Color c, double m) => c.withValues(alpha: (c.a * m).clamp(0.0, 1.0));

Path smoothPath(List<Offset> pts) {
  final p = Path();
  if (pts.isEmpty) return p;
  p.moveTo(pts[0].dx, pts[0].dy);
  if (pts.length == 1) {
    p.lineTo(pts[0].dx + 0.01, pts[0].dy);
    return p;
  }
  for (var i = 1; i < pts.length - 1; i++) {
    final a = pts[i];
    final b = pts[i + 1];
    p.quadraticBezierTo(a.dx, a.dy, (a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
  }
  p.lineTo(pts.last.dx, pts.last.dy);
  return p;
}

void withSym(Canvas c, Sym sym, Offset center, VoidCallback draw) {
  void mirror(double sx, double sy) {
    c.save();
    c.translate(center.dx, center.dy);
    c.scale(sx, sy);
    c.translate(-center.dx, -center.dy);
    draw();
    c.restore();
  }

  void rot(double a, bool flip) {
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(a);
    if (flip) c.scale(-1, 1);
    c.translate(-center.dx, -center.dy);
    draw();
    c.restore();
  }

  switch (sym) {
    case Sym.none:
      draw();
    case Sym.mirrorX:
      draw();
      mirror(-1, 1);
    case Sym.mirrorY:
      draw();
      mirror(1, -1);
    case Sym.quad:
      draw();
      mirror(-1, 1);
      mirror(1, -1);
      mirror(-1, -1);
    case Sym.radial6:
      for (var k = 0; k < 6; k++) {
        rot(k * math.pi / 3, false);
      }
    case Sym.kaleido12:
      for (var k = 0; k < 6; k++) {
        rot(k * math.pi / 3, false);
        rot(k * math.pi / 3, true);
      }
  }
}

Paint _strokePaint(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..isAntiAlias = true;

void drawStroke(Canvas c, StrokeEl s) {
  final pts = s.points;
  if (pts.isEmpty) return;
  switch (s.tool) {
    case Tool.marker:
      c.drawPath(smoothPath(pts), _strokePaint(alphaMul(s.color, 0.45), s.width * 1.4));
    case Tool.neon:
      final np = smoothPath(pts);
      c.drawPath(
          np,
          _strokePaint(alphaMul(s.color, 0.9), s.width * 1.8)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.width * 0.7 + 2));
      c.drawPath(np, _strokePaint(s.color, s.width * 0.7));
      c.drawPath(np,
          _strokePaint(Color.lerp(s.color, Colors.white, 0.75)!, math.max(1.0, s.width * 0.3)));
    case Tool.rainbow:
      final alpha = s.color.a;
      if (pts.length == 1) {
        c.drawCircle(pts[0], s.width / 2,
            Paint()..color = HSVColor.fromAHSV(alpha, (s.seed % 360).toDouble(), 0.85, 1).toColor());
        return;
      }
      for (var i = 1; i < pts.length; i++) {
        final hue = ((s.seed + i * 5) % 360).toDouble();
        c.drawLine(pts[i - 1], pts[i],
            _strokePaint(HSVColor.fromAHSV(alpha, hue, 0.85, 1).toColor(), s.width));
      }
    case Tool.spray:
      final srnd = math.Random(s.seed);
      final radius = s.width * 1.3;
      final dots = <Offset>[];
      for (final p in pts) {
        for (var k = 0; k < 12; k++) {
          final a = srnd.nextDouble() * math.pi * 2;
          final r = radius * math.sqrt(srnd.nextDouble());
          dots.add(Offset(p.dx + math.cos(a) * r, p.dy + math.sin(a) * r));
        }
      }
      c.drawPoints(ui.PointMode.points, dots,
          _strokePaint(s.color, math.max(1.2, s.width / 9)));
    case Tool.crayon:
      final crnd = math.Random(s.seed);
      for (var k = 0; k < 4; k++) {
        final dx = (crnd.nextDouble() * 2 - 1) * s.width * 0.22;
        final dy = (crnd.nextDouble() * 2 - 1) * s.width * 0.22;
        final shifted = [for (final p in pts) p.translate(dx, dy)];
        c.drawPath(smoothPath(shifted), _strokePaint(alphaMul(s.color, 0.45), s.width * 0.55));
      }
      final grain = <Offset>[];
      for (final p in pts) {
        for (var k = 0; k < 3; k++) {
          grain.add(p.translate((crnd.nextDouble() * 2 - 1) * s.width * 0.5,
              (crnd.nextDouble() * 2 - 1) * s.width * 0.5));
        }
      }
      c.drawPoints(ui.PointMode.points, grain, _strokePaint(alphaMul(s.color, 0.5), 1.4));
    case Tool.calligraphy:
      final nib = Offset(math.cos(-math.pi / 4), math.sin(-math.pi / 4)) * (s.width * 0.6);
      final cpath = Path();
      if (pts.length == 1) {
        final a = pts[0];
        cpath.addPolygon([a - nib, a + nib, a + nib + const Offset(1, 1), a - nib + const Offset(1, 1)], true);
      }
      for (var i = 1; i < pts.length; i++) {
        final a = pts[i - 1];
        final b = pts[i];
        final d = b - a;
        final cross = d.dx * nib.dy - d.dy * nib.dx;
        var poly = <Offset>[a - nib, a + nib, b + nib, b - nib];
        if (cross < 0) poly = poly.reversed.toList();
        cpath.addPolygon(poly, true);
      }
      c.drawPath(cpath, Paint()
        ..color = s.color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true);
    case Tool.eraser:
      c.drawPath(smoothPath(pts), _strokePaint(Colors.black, s.width)..blendMode = BlendMode.clear);
    default:
      c.drawPath(smoothPath(pts), _strokePaint(s.color, s.width));
  }
}

Path starPath(Rect r, {int n = 5, double inner = 0.45}) {
  final p = Path();
  final cx = r.center.dx, cy = r.center.dy;
  final rx = r.width / 2, ry = r.height / 2;
  for (var i = 0; i < n * 2; i++) {
    final k = i.isEven ? 1.0 : inner;
    final a = -math.pi / 2 + i * math.pi / n;
    final pt = Offset(cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k);
    if (i == 0) {
      p.moveTo(pt.dx, pt.dy);
    } else {
      p.lineTo(pt.dx, pt.dy);
    }
  }
  p.close();
  return p;
}

Path heartPath(Rect r) {
  final w = r.width, h = r.height, x = r.left, y = r.top;
  return Path()
    ..moveTo(x + w / 2, y + h * 0.28)
    ..cubicTo(x + w * 0.15, y - h * 0.08, x - w * 0.18, y + h * 0.45, x + w / 2, y + h)
    ..cubicTo(x + w * 1.18, y + h * 0.45, x + w * 0.85, y - h * 0.08, x + w / 2, y + h * 0.28)
    ..close();
}

void drawShape(Canvas c, ShapeEl s) {
  final paint = Paint()
    ..color = s.color
    ..strokeWidth = s.width
    ..style = s.filled ? PaintingStyle.fill : PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..isAntiAlias = true;
  final r = Rect.fromPoints(s.start, s.end);
  switch (s.kind) {
    case ShapeKind.line:
      c.drawLine(s.start, s.end, _strokePaint(s.color, s.width));
    case ShapeKind.arrow:
      final sp = _strokePaint(s.color, s.width);
      c.drawLine(s.start, s.end, sp);
      final d = s.end - s.start;
      if (d.distance > 2) {
        final ang = math.atan2(d.dy, d.dx);
        final len = math.max(s.width * 3, 18.0);
        for (final da in [math.pi * 0.82, -math.pi * 0.82]) {
          c.drawLine(s.end, s.end + Offset(math.cos(ang + da), math.sin(ang + da)) * len, sp);
        }
      }
    case ShapeKind.rect:
      c.drawRect(r, paint);
    case ShapeKind.circle:
      c.drawOval(r, paint);
    case ShapeKind.triangle:
      c.drawPath(
          Path()
            ..moveTo(r.center.dx, r.top)
            ..lineTo(r.right, r.bottom)
            ..lineTo(r.left, r.bottom)
            ..close(),
          paint);
    case ShapeKind.star:
      c.drawPath(starPath(r), paint);
    case ShapeKind.heart:
      c.drawPath(heartPath(r), paint);
    case ShapeKind.diamond:
      c.drawPath(
          Path()
            ..moveTo(r.center.dx, r.top)
            ..lineTo(r.right, r.center.dy)
            ..lineTo(r.center.dx, r.bottom)
            ..lineTo(r.left, r.center.dy)
            ..close(),
          paint);
  }
}

// ---------- Objek: stiker, emoji, teks, label ----------

TextPainter objTextPainter(ObjEl o, {bool outlinePass = false}) {
  final isLabel = o.kind == ObjKind.label;
  final style = TextStyle(
    fontSize: o.size,
    fontWeight: FontWeight.w800,
    fontFamily: o.fontFamily,
    height: 1.15,
    color: outlinePass ? null : (isLabel ? Colors.white : o.color),
    foreground: outlinePass
        ? (Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(2.0, o.size * 0.16)
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white)
        : null,
    shadows: (o.textStyle == 2 && !outlinePass)
        ? [
            Shadow(
                color: const Color(0x66000000),
                offset: Offset(o.size * 0.06, o.size * 0.06),
                blurRadius: o.size * 0.08)
          ]
        : null,
  );
  return TextPainter(
    text: TextSpan(text: o.text, style: style),
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
  )..layout();
}

TextPainter emojiPainter(ObjEl o) => TextPainter(
      text: TextSpan(text: o.text, style: TextStyle(fontSize: o.size * 0.8, height: 1.0)),
      textDirection: TextDirection.ltr,
    )..layout();

Size objBounds(ObjEl o) {
  if (o.kind == ObjKind.emoji || o.kind == ObjKind.image) return Size(o.size, o.size);
  final s = objTextPainter(o).size;
  if (o.kind == ObjKind.text) return s;
  return Size(s.width + o.size * 1.0, s.height + o.size * 0.5);
}

void drawObj(Canvas c, ObjEl o) {
  c.save();
  c.translate(o.pos.dx, o.pos.dy);
  c.rotate(o.rotation);
  if (o.flip) c.scale(-1, 1);
  switch (o.kind) {
    case ObjKind.image:
      final img = o.image;
      if (img != null) {
        final half = o.size / 2;
        c.drawImageRect(
            img,
            Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
            Rect.fromLTWH(-half, -half, o.size, o.size),
            Paint()..filterQuality = FilterQuality.medium);
      }
    case ObjKind.emoji:
      final etp = emojiPainter(o);
      etp.paint(c, Offset(-etp.width / 2, -etp.height / 2));
    case ObjKind.text:
      if (o.textStyle == 1) {
        final op = objTextPainter(o, outlinePass: true);
        op.paint(c, Offset(-op.width / 2, -op.height / 2));
      }
      final ttp = objTextPainter(o);
      ttp.paint(c, Offset(-ttp.width / 2, -ttp.height / 2));
    case ObjKind.label:
      final ltp = objTextPainter(o);
      final b = objBounds(o);
      final rr = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: b.width, height: b.height),
          Radius.circular(b.height / 2));
      c.drawRRect(rr.inflate(o.size * 0.14), Paint()..color = Colors.white);
      c.drawRRect(rr, Paint()..color = o.bgColor);
      ltp.paint(c, Offset(-ltp.width / 2, -ltp.height / 2));
  }
  c.restore();
}

bool hitObj(ObjEl o, Offset p) {
  final d = p - o.pos;
  final cs = math.cos(-o.rotation), sn = math.sin(-o.rotation);
  final lx = d.dx * cs - d.dy * sn;
  final ly = d.dx * sn + d.dy * cs;
  final b = objBounds(o);
  const pad = 14.0;
  return lx.abs() <= b.width / 2 + pad && ly.abs() <= b.height / 2 + pad;
}

void drawSelection(Canvas c, ObjEl o, double viewScale) {
  final b = objBounds(o);
  c.save();
  c.translate(o.pos.dx, o.pos.dy);
  c.rotate(o.rotation);
  final pad = 8 / viewScale;
  final r = Rect.fromCenter(center: Offset.zero, width: b.width + pad * 2, height: b.height + pad * 2);
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2 / viewScale
    ..color = const Color(0xFF00B7FF);
  c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(8 / viewScale)), line);
  final dot = Paint()..color = const Color(0xFF00B7FF);
  final white = Paint()..color = Colors.white;
  for (final p in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
    c.drawCircle(p, 7 / viewScale, white);
    c.drawCircle(p, 5 / viewScale, dot);
  }
  c.restore();
}

// ---------- Latar & seluruh gambar ----------

void paintBackground(Canvas c, Size size, BgSettings bg) {
  final r = Offset.zero & size;
  c.drawRect(r, Paint()..color = bg.color);
  final img = bg.photo;
  if (img != null) {
    final iw = img.width.toDouble(), ih = img.height.toDouble();
    final sc = math.max(size.width / iw, size.height / ih);
    final sw = size.width / sc, sh = size.height / sc;
    final src = Rect.fromLTWH((iw - sw) / 2, (ih - sh) / 2, sw, sh);
    c.drawImageRect(
        img,
        src,
        r,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(0, 0, 0, bg.photoOpacity));
  }
  if (bg.pattern == BgPattern.none) return;
  final dark = bg.color.computeLuminance() < 0.4;
  final lp = Paint()
    ..color = dark ? const Color(0x33FFFFFF) : const Color(0x40598BFF)
    ..strokeWidth = 1;
  const gap = 32.0;
  switch (bg.pattern) {
    case BgPattern.lines:
      for (var y = gap; y < size.height; y += gap) {
        c.drawLine(Offset(0, y), Offset(size.width, y), lp);
      }
    case BgPattern.grid:
      for (var y = gap; y < size.height; y += gap) {
        c.drawLine(Offset(0, y), Offset(size.width, y), lp);
      }
      for (var x = gap; x < size.width; x += gap) {
        c.drawLine(Offset(x, 0), Offset(x, size.height), lp);
      }
    case BgPattern.dots:
      final pts = <Offset>[];
      for (var y = gap; y < size.height; y += gap) {
        for (var x = gap; x < size.width; x += gap) {
          pts.add(Offset(x, y));
        }
      }
      c.drawPoints(ui.PointMode.points, pts,
          Paint()
            ..color = lp.color.withValues(alpha: 0.6)
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round);
    case BgPattern.none:
      break;
  }
}

void drawElement(Canvas c, DrawElement e) {
  if (e is StrokeEl) {
    withSym(c, e.sym, e.center, () => drawStroke(c, e));
  } else if (e is ShapeEl) {
    withSym(c, e.sym, e.center, () => drawShape(c, e));
  } else if (e is FillEl) {
    c.drawImageRect(
        e.image,
        Rect.fromLTWH(0, 0, e.image.width.toDouble(), e.image.height.toDouble()),
        e.dst,
        Paint()..filterQuality = FilterQuality.medium);
  } else if (e is ObjEl) {
    drawObj(c, e);
  }
}

void paintElements(Canvas c, List<DrawElement> els) {
  for (final e in els) {
    drawElement(c, e);
  }
}

/// Gambar lengkap (latar + semua elemen) – dipakai untuk ekspor, ember & pipet.
void paintScene(Canvas c, Size size, BgSettings bg, List<DrawElement> els) {
  paintBackground(c, size, bg);
  c.saveLayer(Offset.zero & size, Paint());
  paintElements(c, els);
  c.restore();
}

Future<ui.Image> renderSceneImage(
    Size size, BgSettings bg, List<DrawElement> els, double scale) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.scale(scale);
  paintScene(c, size, bg, els);
  final pic = rec.endRecording();
  final img = await pic.toImage(
      math.max(1, (size.width * scale).round()), math.max(1, (size.height * scale).round()));
  return img;
}

// ---------- Ember (flood fill) ----------

class FillJob {
  FillJob(this.rgba, this.w, this.h, this.x, this.y, this.color, this.tol);
  final Uint8List rgba;
  final int w, h, x, y;
  final int color; // ARGB
  final int tol;
}

/// Dijalankan di isolate (compute). Mengembalikan gambar RGBA hasil isian atau null.
Uint8List? floodFill(FillJob j) {
  final w = j.w, h = j.h, src = j.rgba, tol = j.tol;
  if (j.x < 0 || j.y < 0 || j.x >= w || j.y >= h) return null;
  final i0 = (j.y * w + j.x) * 4;
  final tr = src[i0], tg = src[i0 + 1], tb = src[i0 + 2], ta = src[i0 + 3];
  final fa = (j.color >> 24) & 255, fr = (j.color >> 16) & 255, fg = (j.color >> 8) & 255, fb = j.color & 255;
  if ((tr - fr).abs() < 3 && (tg - fg).abs() < 3 && (tb - fb).abs() < 3 && fa == 255) return null;

  final mask = Uint8List(w * h);
  bool match(int p) {
    final i = p * 4;
    return (src[i] - tr).abs() <= tol &&
        (src[i + 1] - tg).abs() <= tol &&
        (src[i + 2] - tb).abs() <= tol &&
        (src[i + 3] - ta).abs() <= tol;
  }

  final stack = <int>[j.y * w + j.x];
  while (stack.isNotEmpty) {
    final p = stack.removeLast();
    if (mask[p] != 0) continue;
    final y = p ~/ w;
    final x = p % w;
    var lx = x;
    while (lx > 0 && mask[y * w + lx - 1] == 0 && match(y * w + lx - 1)) {
      lx--;
    }
    var rx = x;
    while (rx < w - 1 && mask[y * w + rx + 1] == 0 && match(y * w + rx + 1)) {
      rx++;
    }
    for (var xx = lx; xx <= rx; xx++) {
      mask[y * w + xx] = 1;
    }
    for (var k = 0; k < 2; k++) {
      final ny = k == 0 ? y - 1 : y + 1;
      if (ny < 0 || ny >= h) continue;
      var inSpan = false;
      for (var xx = lx; xx <= rx; xx++) {
        final q = ny * w + xx;
        final ok = mask[q] == 0 && match(q);
        if (ok && !inSpan) {
          stack.add(q);
          inSpan = true;
        } else if (!ok) {
          inSpan = false;
        }
      }
    }
  }

  // Lebarkan 1 piksel supaya tepi garis yang halus ikut tertutup.
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = y * w + x;
      var on = mask[p] == 1;
      if (!on) {
        on = (x > 0 && mask[p - 1] == 1) ||
            (x < w - 1 && mask[p + 1] == 1) ||
            (y > 0 && mask[p - w] == 1) ||
            (y < h - 1 && mask[p + w] == 1);
      }
      if (on) {
        final i = p * 4;
        out[i] = fr;
        out[i + 1] = fg;
        out[i + 2] = fb;
        out[i + 3] = fa;
      }
    }
  }
  return out;
}
