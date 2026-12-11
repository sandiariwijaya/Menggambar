import 'dart:ui' as ui;

import 'package:flutter/material.dart';

enum Tool {
  pen,
  marker,
  neon,
  rainbow,
  spray,
  crayon,
  calligraphy,
  eraser,
  shape,
  fill,
  text,
  sticker,
  picker,
  move,
}

bool isFreehand(Tool t) =>
    t == Tool.pen ||
    t == Tool.marker ||
    t == Tool.neon ||
    t == Tool.rainbow ||
    t == Tool.spray ||
    t == Tool.crayon ||
    t == Tool.calligraphy ||
    t == Tool.eraser;

enum ShapeKind { line, arrow, rect, circle, triangle, star, heart, diamond }

enum Sym { none, mirrorX, mirrorY, quad, radial6, kaleido12 }

enum BgPattern { none, lines, grid, dots }

abstract class DrawElement {
  const DrawElement();
}

class StrokeEl extends DrawElement {
  StrokeEl({
    required this.tool,
    required this.color,
    required this.width,
    required this.points,
    required this.sym,
    required this.center,
    required this.seed,
  });
  final Tool tool;
  final Color color;
  final double width;
  final List<Offset> points;
  final Sym sym;
  final Offset center;
  final int seed;
}

class ShapeEl extends DrawElement {
  ShapeEl({
    required this.kind,
    required this.color,
    required this.width,
    required this.start,
    required this.end,
    required this.filled,
    required this.sym,
    required this.center,
  });
  final ShapeKind kind;
  final Color color;
  final double width;
  final Offset start;
  Offset end;
  final bool filled;
  final Sym sym;
  final Offset center;
}

class FillEl extends DrawElement {
  FillEl(this.image, this.dst);
  final ui.Image image;
  final Rect dst;
}

enum ObjKind { emoji, image, text, label }

class ObjEl extends DrawElement {
  ObjEl({
    required this.kind,
    this.text = '',
    this.image,
    this.assetPath,
    this.color = Colors.black,
    this.bgColor = const Color(0xFFFF4F9A),
    this.fontFamily,
    this.textStyle = 0,
    required this.pos,
    required this.size,
    this.rotation = 0,
    this.flip = false,
  });

  ObjKind kind;
  String text;
  ui.Image? image;
  String? assetPath;
  Color color;
  Color bgColor;
  String? fontFamily;

  /// 0 biasa, 1 garis tepi putih, 2 bayangan
  int textStyle;
  Offset pos;

  /// emoji/gambar: lebar kotak; teks/label: ukuran huruf
  double size;
  double rotation;
  bool flip;

  ObjEl copy() => ObjEl(
        kind: kind,
        text: text,
        image: image,
        assetPath: assetPath,
        color: color,
        bgColor: bgColor,
        fontFamily: fontFamily,
        textStyle: textStyle,
        pos: pos,
        size: size,
        rotation: rotation,
        flip: flip,
      );
}

class BgSettings {
  BgSettings({
    this.color = Colors.white,
    this.pattern = BgPattern.none,
    this.photo,
    this.photoOpacity = 1.0,
  });
  Color color;
  BgPattern pattern;
  ui.Image? photo;
  double photoOpacity;

  BgSettings copy() => BgSettings(
      color: color, pattern: pattern, photo: photo, photoOpacity: photoOpacity);
}
