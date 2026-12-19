import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'color_picker.dart';
import 'credit.dart';
import 'main.dart';
import 'models.dart';
import 'native.dart';
import 'render.dart';
import 'stickers.dart';

class _ToolInfo {
  const _ToolInfo(this.tool, this.icon, this.label);
  final Tool tool;
  final IconData icon;
  final String label;
}

const _tools = [
  _ToolInfo(Tool.pen, Icons.edit, 'Pena'),
  _ToolInfo(Tool.marker, Icons.border_color, 'Spidol'),
  _ToolInfo(Tool.neon, Icons.flare, 'Neon'),
  _ToolInfo(Tool.rainbow, Icons.looks, 'Pelangi'),
  _ToolInfo(Tool.spray, Icons.blur_on, 'Semprot'),
  _ToolInfo(Tool.crayon, Icons.gesture, 'Krayon'),
  _ToolInfo(Tool.calligraphy, Icons.history_edu, 'Kaligrafi'),
  _ToolInfo(Tool.eraser, Icons.cleaning_services, 'Hapus'),
  _ToolInfo(Tool.shape, Icons.category, 'Bentuk'),
  _ToolInfo(Tool.fill, Icons.format_color_fill, 'Ember'),
  _ToolInfo(Tool.text, Icons.text_fields, 'Teks'),
  _ToolInfo(Tool.sticker, Icons.emoji_emotions, 'Stiker'),
  _ToolInfo(Tool.picker, Icons.colorize, 'Pipet'),
  _ToolInfo(Tool.move, Icons.open_with, 'Geser'),
];

const _shapeIcons = <ShapeKind, IconData>{
  ShapeKind.line: Icons.horizontal_rule,
  ShapeKind.arrow: Icons.north_east,
  ShapeKind.rect: Icons.crop_square,
  ShapeKind.circle: Icons.circle_outlined,
  ShapeKind.triangle: Icons.change_history,
  ShapeKind.star: Icons.star_border,
  ShapeKind.heart: Icons.favorite_border,
  ShapeKind.diamond: Icons.crop_square,
};

const _symNames = <Sym, String>{
  Sym.none: 'Mati',
  Sym.mirrorX: 'Cermin ↔',
  Sym.mirrorY: 'Cermin ↕',
  Sym.quad: '4 Arah',
  Sym.radial6: 'Radial 6',
  Sym.kaleido12: 'Kaleidoskop',
};

const _fonts = <String?, String>{
  null: 'Standar',
  'casual': 'Santai',
  'cursive': 'Sambung',
  'serif': 'Klasik',
  'monospace': 'Mesin Ketik',
};

class _Snap {
  _Snap(this.els, this.bg);
  final List<DrawElement> els;
  final BgSettings bg;
}

class DrawingPage extends StatefulWidget {
  const DrawingPage({super.key, this.userName = ''});
  final String userName;

  @override
  State<DrawingPage> createState() => _DrawingPageState();
}

class _DrawingPageState extends State<DrawingPage> {
  // ----- data gambar -----
  List<DrawElement> _elements = [];
  BgSettings _bg = BgSettings();
  final List<_Snap> _undo = [];
  final List<_Snap> _redo = [];
  bool _dirty = false;

  // ----- alat -----
  Tool _tool = Tool.pen;
  ShapeKind _shape = ShapeKind.circle;
  bool _shapeFilled = false;
  Sym _sym = Sym.none;
  Color _color = const Color(0xFFFF4F9A);
  double _width = 10;
  final List<Color> _recent = [];
  Tool _toolBeforePicker = Tool.pen;

  // ----- kanvas & tampilan -----
  Size? _cs; // ukuran kanvas (logis)
  Size _area = Size.zero;
  double _zoom = 1;
  Offset _pan = Offset.zero;
  double _viewRot = 0; // putaran kertas (radian)
  final _repaint = ValueNotifier<int>(0);

  // ----- cache gambar -----
  int _elVer = 0, _bgVer = 0;
  int _elPicVer = -1, _bgPicVer = -1;
  ui.Picture? _elPic, _bgPic;

  // ----- interaksi -----
  final Map<int, Offset> _pointers = {};
  DrawElement? _current;
  ObjEl? _selected;
  ObjEl? _dragObj;
  Offset _dragOffset = Offset.zero;
  bool _dragUndoPushed = false;
  bool _gesture = false;
  bool _gestureObj = false;
  Offset _g0Focal = Offset.zero;
  double _g0Dist = 1, _g0Angle = 0, _g0Size = 1, _g0Rot = 0;
  double _g0ViewRot = 0, _g0Scale = 1, _rotOffset = 0;
  bool _rotEngaged = false;
  Offset _g0CanvasPt = Offset.zero;
  Offset? _tapStart;
  bool _tapCandidate = false;
  bool _busy = false;
  String _busyText = '';
  final Map<String, ui.Image> _stickerImgs = {};

  @override
  void initState() {
    super.initState();
    _loadStickers();
  }

  @override
  void dispose() {
    _repaint.dispose();
    super.dispose();
  }

  Future<void> _loadStickers() async {
    for (final n in characterNames) {
      final path = stickerAsset(n);
      try {
        final data = await rootBundle.load(path);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        final frame = await codec.getNextFrame();
        _stickerImgs[path] = frame.image;
      } catch (_) {}
    }
  }

  // ================= view transform =================
  /// Skala agar kertas (yang sedang diputar) pas di layar.
  double _baseScaleFor(double rot) {
    final cs = _cs!;
    final c = math.cos(rot).abs(), sn = math.sin(rot).abs();
    final bw = cs.width * c + cs.height * sn;
    final bh = cs.width * sn + cs.height * c;
    return math.min(_area.width / bw, _area.height / bh);
  }

  double get _baseScale => _baseScaleFor(_viewRot);

  double get _scale => _baseScale * _zoom;

  Offset get _areaCenter => _area.center(Offset.zero);

  Offset _rotateVec(Offset v, double a) {
    final c = math.cos(a), sn = math.sin(a);
    return Offset(v.dx * c - v.dy * sn, v.dx * sn + v.dy * c);
  }

  Offset _toCanvas(Offset p) => _center + _rotateVec((p - _areaCenter - _pan) / _scale, -_viewRot);

  double _normRot(double a) {
    var x = a % (2 * math.pi);
    if (x > math.pi) x -= 2 * math.pi;
    return x;
  }

  /// Ubah putaran/zoom dengan titik di tengah layar tetap di tempat.
  void _setViewAroundCenter(double rot, double zoom) {
    if (_cs == null) return;
    final cp = _toCanvas(_areaCenter);
    _viewRot = _normRot(rot);
    _zoom = zoom.clamp(0.4, 8.0);
    _pan = -_rotateVec((cp - _center) * _scale, _viewRot);
    _viewTouched();
  }

  void _viewTouched() {
    _repaint.value++;
    final changed = (_zoom - 1).abs() > 0.01 || _viewRot.abs() > 0.001 || _pan.distance > 1;
    if (changed != _zoomShown) setState(() => _zoomShown = changed);
  }

  void _snapRotation() {
    const step = math.pi / 2;
    final snapped = (_viewRot / step).round() * step;
    if ((snapped - _viewRot).abs() < 0.12 && snapped != _viewRot) {
      _setViewAroundCenter(snapped, _zoom);
    }
  }

  Offset get _center => _cs!.center(Offset.zero);

  // ================= cache =================
  ui.Picture get _bgPicture {
    if (_bgPic == null || _bgPicVer != _bgVer) {
      final rec = ui.PictureRecorder();
      paintBackground(Canvas(rec), _cs!, _bg);
      _bgPic = rec.endRecording();
      _bgPicVer = _bgVer;
    }
    return _bgPic!;
  }

  ui.Picture get _elPicture {
    if (_elPic == null || _elPicVer != _elVer) {
      final rec = ui.PictureRecorder();
      paintElements(Canvas(rec), _elements);
      _elPic = rec.endRecording();
      _elPicVer = _elVer;
    }
    return _elPic!;
  }

  void _elChanged() {
    _elVer++;
    _dirty = true;
    _repaint.value++;
  }

  // ================= undo / redo =================
  _Snap _snap() => _Snap([for (final e in _elements) e is ObjEl ? e.copy() : e], _bg.copy());

  void _pushUndo() {
    _undo.add(_snap());
    if (_undo.length > 60) _undo.removeAt(0);
    _redo.clear();
  }

  void _restore(_Snap s) {
    _elements = s.els;
    _bg = s.bg;
    _selected = null;
    _elVer++;
    _bgVer++;
    _dirty = true;
    setState(() {});
    _repaint.value++;
  }

  void _doUndo() {
    if (_undo.isEmpty) return;
    _redo.add(_snap());
    _restore(_undo.removeLast());
  }

  void _doRedo() {
    if (_redo.isEmpty) return;
    _undo.add(_snap());
    _restore(_redo.removeLast());
  }

  // ================= pointer handling =================
  void _onDown(PointerDownEvent e) {
    if (_cs == null || _busy) return;
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length == 1) {
      _startSingle(e.localPosition);
    } else if (_pointers.length == 2) {
      _startGesture();
    }
  }

  void _onMove(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.localPosition;
    if (_gesture) {
      if (_pointers.length >= 2) _updateGesture();
      return;
    }
    if (_pointers.length == 1) _moveSingle(e.localPosition);
  }

  void _onUp(PointerEvent e, {bool cancel = false}) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers.remove(e.pointer);
    if (_gesture) {
      if (_pointers.isEmpty) {
        _gesture = false;
        if (_gestureObj) {
          setState(() {});
        } else {
          _snapRotation();
        }
      } else if (_pointers.length == 1) {
        // sisa satu jari: jangan mulai menggambar baru
      }
      return;
    }
    if (_pointers.isEmpty) _endSingle(e.localPosition, cancel);
  }

  void _startSingle(Offset local) {
    final cp = _toCanvas(local);
    _tapStart = local;
    _tapCandidate = true;
    _dragObj = null;
    if (isFreehand(_tool)) {
      _current = StrokeEl(
        tool: _tool,
        color: _color,
        width: _tool == Tool.eraser ? _width * 2 : _width,
        points: [cp],
        sym: _tool == Tool.eraser ? Sym.none : _sym,
        center: _center,
        seed: math.Random().nextInt(1 << 30),
      );
      _repaint.value++;
    } else if (_tool == Tool.shape) {
      _current = ShapeEl(
        kind: _shape,
        color: _color,
        width: _width,
        start: cp,
        end: cp,
        filled: _shapeFilled,
        sym: _sym,
        center: _center,
      );
    } else if (_tool == Tool.move || _tool == Tool.sticker || _tool == Tool.text) {
      final hit = _hitTest(cp);
      if (hit != null) {
        _dragObj = hit;
        _dragOffset = hit.pos - cp;
        _dragUndoPushed = false;
        if (_selected != hit) setState(() => _selected = hit);
        _tapCandidate = false;
        _repaint.value++;
      }
    }
  }

  void _moveSingle(Offset local) {
    if (_tapStart != null && (local - _tapStart!).distance > 10) _tapCandidate = false;
    final cp = _toCanvas(local);
    final cur = _current;
    if (cur is StrokeEl) {
      if ((cur.points.last - cp).distance >= 1.0) {
        cur.points.add(cp);
        _repaint.value++;
      }
    } else if (cur is ShapeEl) {
      cur.end = cp;
      _repaint.value++;
    } else if (_dragObj != null) {
      if (!_dragUndoPushed) {
        _pushUndo();
        _dragUndoPushed = true;
      }
      _dragObj!.pos = cp + _dragOffset;
      _elChanged();
    }
  }

  void _endSingle(Offset local, bool cancel) {
    final cur = _current;
    _current = null;
    if (cancel) {
      _repaint.value++;
      return;
    }
    if (cur is StrokeEl) {
      _pushUndo();
      _elements.add(cur);
      _elChanged();
      setState(() {});
    } else if (cur is ShapeEl) {
      if ((cur.end - cur.start).distance > 3) {
        _pushUndo();
        _elements.add(cur);
        _elChanged();
        setState(() {});
      } else {
        _repaint.value++;
      }
    } else if (_dragObj != null) {
      _dragObj = null;
      if (_dragUndoPushed) setState(() {});
    } else if (_tapCandidate) {
      final cp = _toCanvas(local);
      switch (_tool) {
        case Tool.fill:
          _doFill(cp);
        case Tool.picker:
          _doPick(cp);
        case Tool.text:
          _createText(cp);
        case Tool.move:
        case Tool.sticker:
          if (_selected != null) setState(() => _selected = null);
          _repaint.value++;
        default:
          break;
      }
    }
    _tapCandidate = false;
  }

  void _startGesture() {
    // batalkan goresan yang sedang dibuat
    _current = null;
    _dragObj = null;
    _tapCandidate = false;
    _gesture = true;
    final pts = _pointers.values.toList();
    _g0Focal = (pts[0] + pts[1]) / 2;
    _g0Dist = math.max(1.0, (pts[0] - pts[1]).distance);
    _g0Angle = math.atan2(pts[1].dy - pts[0].dy, pts[1].dx - pts[0].dx);
    _g0ViewRot = _viewRot;
    _g0Scale = _scale;
    _g0CanvasPt = _toCanvas(_g0Focal);
    _rotEngaged = false;
    _rotOffset = 0;
    final sel = _selected;
    _gestureObj = sel != null && (_tool == Tool.move || _tool == Tool.sticker || _tool == Tool.text);
    if (_gestureObj && sel != null) {
      _pushUndo();
      _g0Size = sel.size;
      _g0Rot = sel.rotation;
    }
    _repaint.value++;
  }

  void _updateGesture() {
    final pts = _pointers.values.toList();
    final focal = (pts[0] + pts[1]) / 2;
    final dist = math.max(1.0, (pts[0] - pts[1]).distance);
    final angle = math.atan2(pts[1].dy - pts[0].dy, pts[1].dx - pts[0].dx);
    final sel = _selected;
    if (_gestureObj && sel != null) {
      final minS = sel.kind == ObjKind.text || sel.kind == ObjKind.label ? 8.0 : 16.0;
      sel.size = (_g0Size * dist / _g0Dist).clamp(minS, 1200.0);
      sel.rotation = _g0Rot + (angle - _g0Angle);
      _elChanged();
      return;
    }
    // zoom, putar & geser kertas; titik di bawah jari tetap di tempat
    final dAngle = _normRot(angle - _g0Angle);
    if (!_rotEngaged && dAngle.abs() > 0.17) {
      _rotEngaged = true;
      _rotOffset = dAngle;
    }
    final newRot = _rotEngaged ? _normRot(_g0ViewRot + dAngle - _rotOffset) : _g0ViewRot;
    final sNew = _g0Scale * dist / _g0Dist;
    _viewRot = newRot;
    _zoom = (sNew / _baseScaleFor(newRot)).clamp(0.4, 8.0);
    _pan = focal - _areaCenter - _rotateVec((_g0CanvasPt - _center) * _scale, _viewRot);
    _viewTouched();
  }

  bool _zoomShown = false;

  void _resetZoom() {
    setState(() {
      _zoom = 1;
      _pan = Offset.zero;
      _viewRot = 0;
      _zoomShown = false;
    });
    _repaint.value++;
  }

  ObjEl? _hitTest(Offset cp) {
    for (var i = _elements.length - 1; i >= 0; i--) {
      final e = _elements[i];
      if (e is ObjEl && hitObj(e, cp)) return e;
    }
    return null;
  }

  // ================= ember & pipet =================
  void _setBusy(bool b, [String text = '']) {
    setState(() {
      _busy = b;
      _busyText = text;
    });
  }

  Future<void> _doFill(Offset cp) async {
    final cs = _cs!;
    if (!(Offset.zero & cs).contains(cp)) return;
    _setBusy(true, 'Mewarnai...');
    try {
      final fs = math.min(2.0, 2000 / math.max(cs.width, cs.height));
      final img = await renderSceneImage(cs, _bg, _elements, fs);
      final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bd == null) return;
      final job = FillJob(bd.buffer.asUint8List(), img.width, img.height, (cp.dx * fs).floor(),
          (cp.dy * fs).floor(), _color.withValues(alpha: 1).toARGB32(), 40);
      final out = await compute(floodFill, job);
      if (out == null) return;
      final c = Completer<ui.Image>();
      ui.decodeImageFromPixels(out, img.width, img.height, ui.PixelFormat.rgba8888, c.complete);
      final fillImg = await c.future;
      _pushUndo();
      _elements.add(FillEl(fillImg, Offset.zero & cs));
      _elChanged();
    } catch (e) {
      _toast('Gagal mewarnai: $e');
    } finally {
      if (mounted) _setBusy(false);
    }
  }

  Future<void> _doPick(Offset cp) async {
    final cs = _cs!;
    if (!(Offset.zero & cs).contains(cp)) return;
    final img = await renderSceneImage(cs, _bg, _elements, 1);
    final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (bd == null) return;
    final x = cp.dx.floor().clamp(0, img.width - 1);
    final y = cp.dy.floor().clamp(0, img.height - 1);
    final i = (y * img.width + x) * 4;
    final px = bd.buffer.asUint8List();
    final col = Color.fromARGB(255, px[i], px[i + 1], px[i + 2]);
    _setColor(col);
    setState(() => _tool = _toolBeforePicker);
    _toast('Warna diambil!');
  }

  // ================= warna =================
  void _setColor(Color c) {
    setState(() {
      _color = c;
      _recent.removeWhere((x) => x.toARGB32() == c.toARGB32());
      _recent.insert(0, c);
      if (_recent.length > 8) _recent.removeLast();
    });
    final sel = _selected;
    if (sel != null && (sel.kind == ObjKind.text || sel.kind == ObjKind.label)) {
      _pushUndo();
      if (sel.kind == ObjKind.label) {
        sel.bgColor = c;
      } else {
        sel.color = c;
      }
      _elChanged();
    }
  }

  Future<void> _openColorDialog() async {
    final c = await showColorDialog(context, _color, _recent);
    if (c != null) _setColor(c);
  }

  // ================= teks =================
  Future<void> _createText(Offset cp, {ObjEl? edit}) async {
    final ctl = TextEditingController(text: edit?.text ?? '');
    String? font = edit?.fontFamily;
    var style = edit?.textStyle ?? 1;
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        return AlertDialog(
          title: Text(edit == null ? 'Tulis Teks' : 'Ubah Teks', style: const TextStyle(fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: ctl,
                    autofocus: true,
                    maxLines: 3,
                    minLines: 1,
                    style: TextStyle(fontFamily: font, fontSize: 20, fontWeight: FontWeight.w700),
                    decoration: const InputDecoration(hintText: 'Ketik di sini...', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  const Text('Huruf', style: TextStyle(fontWeight: FontWeight.w700)),
                  Wrap(spacing: 6, children: [
                    for (final f in _fonts.entries)
                      ChoiceChip(
                        label: Text(f.value, style: TextStyle(fontFamily: f.key)),
                        selected: font == f.key,
                        onSelected: (_) => setS(() => font = f.key),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  const Text('Gaya', style: TextStyle(fontWeight: FontWeight.w700)),
                  Wrap(spacing: 6, children: [
                    for (final s in const {0: 'Biasa', 1: 'Garis Tepi', 2: 'Bayangan'}.entries)
                      ChoiceChip(
                        label: Text(s.value),
                        selected: style == s.key,
                        onSelected: (_) => setS(() => style = s.key),
                      ),
                  ]),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('OK')),
          ],
        );
      }),
    );
    final text = ctl.text.trim();
    ctl.dispose();
    if (res != true || text.isEmpty) return;
    _pushUndo();
    if (edit != null) {
      edit.text = text;
      edit.fontFamily = font;
      edit.textStyle = style;
    } else {
      final o = ObjEl(
        kind: ObjKind.text,
        text: text,
        color: _color.withValues(alpha: 1),
        fontFamily: font,
        textStyle: style,
        pos: cp,
        size: math.max(18.0, _cs!.shortestSide * 0.075),
      );
      _elements.add(o);
      _selected = o;
    }
    _elChanged();
    setState(() {});
  }

  // ================= stiker =================
  Future<void> _openStickers() async {
    final def = await showModalBottomSheet<StickerDef>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      backgroundColor: const Color(0xFFF6F3FF),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => const StickerSheet(),
    );
    if (def == null || !mounted) return;
    final cs = _cs!;
    var pos = _toCanvas(_area.center(Offset.zero));
    pos = Offset(pos.dx.clamp(20.0, cs.width - 20), pos.dy.clamp(20.0, cs.height - 20));
    ObjEl o;
    if (def.asset != null) {
      var img = _stickerImgs[def.asset!];
      if (img == null) {
        final data = await rootBundle.load(def.asset!);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        img = (await codec.getNextFrame()).image;
        _stickerImgs[def.asset!] = img;
      }
      o = ObjEl(kind: ObjKind.image, image: img, assetPath: def.asset, pos: pos, size: cs.shortestSide * 0.32);
    } else if (def.label != null) {
      o = ObjEl(
          kind: ObjKind.label,
          text: def.label!,
          bgColor: def.bg ?? kPink,
          pos: pos,
          size: math.max(16.0, cs.shortestSide * 0.06));
    } else {
      o = ObjEl(kind: ObjKind.emoji, text: def.emoji ?? '⭐', pos: pos, size: cs.shortestSide * 0.26);
    }
    _pushUndo();
    _elements.add(o);
    _elChanged();
    setState(() {
      _selected = o;
      _tool = Tool.move;
    });
    _popIn(o);
  }

  /// Animasi kecil "muncul" saat stiker ditempel.
  void _popIn(ObjEl o) {
    final target = o.size;
    var t = 0.0;
    Timer.periodic(const Duration(milliseconds: 16), (timer) {
      t += 0.08;
      if (t >= 1 || !mounted) {
        o.size = target;
        timer.cancel();
      } else {
        final k = 1 - math.pow(1 - t, 3).toDouble();
        o.size = target * (0.3 + 0.7 * k + 0.12 * math.sin(t * math.pi));
      }
      _elVer++;
      _repaint.value++;
    });
  }

  // ================= objek terpilih =================
  void _objAction(String a) {
    final o = _selected;
    if (o == null) return;
    switch (a) {
      case 'delete':
        _pushUndo();
        _elements.remove(o);
        _selected = null;
      case 'dup':
        _pushUndo();
        final c = o.copy()..pos = o.pos + const Offset(24, 24);
        _elements.add(c);
        _selected = c;
      case 'flip':
        _pushUndo();
        o.flip = !o.flip;
      case 'front':
        _pushUndo();
        _elements.remove(o);
        _elements.add(o);
      case 'done':
        _selected = null;
      case 'edit':
        _createText(o.pos, edit: o);
        return;
    }
    _elChanged();
    setState(() {});
  }

  // ================= latar =================
  Future<void> _openBackground() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        void change(void Function() f) {
          _pushUndo();
          f();
          _bgVer++;
          _dirty = true;
          _repaint.value++;
          setS(() {});
        }

        const bgColors = [
          Colors.white,
          Color(0xFFFFF8E7),
          Color(0xFFFFE4F0),
          Color(0xFFE3F2FF),
          Color(0xFFE6FFF2),
          Color(0xFFF0E8FF),
          Color(0xFFFFF3B0),
          Color(0xFF1B1F3B),
          Colors.black,
        ];
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Kertas & Latar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                const Text('Warna kertas', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final c in bgColors)
                    GestureDetector(
                      onTap: () => change(() => _bg.color = c),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: _bg.color.toARGB32() == c.toARGB32() ? kPink : Colors.black26,
                              width: _bg.color.toARGB32() == c.toARGB32() ? 4 : 1.5),
                        ),
                      ),
                    ),
                ]),
                const SizedBox(height: 14),
                const Text('Pola kertas', style: TextStyle(fontWeight: FontWeight.w700)),
                Wrap(spacing: 8, children: [
                  for (final p in const {
                    BgPattern.none: 'Polos',
                    BgPattern.lines: 'Bergaris',
                    BgPattern.grid: 'Kotak-kotak',
                    BgPattern.dots: 'Titik-titik',
                  }.entries)
                    ChoiceChip(
                      label: Text(p.value),
                      selected: _bg.pattern == p.key,
                      onSelected: (_) => change(() => _bg.pattern = p.key),
                    ),
                ]),
                const SizedBox(height: 14),
                const Text('Foto latar (untuk dijiplak / dihias)', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Row(children: [
                  FilledButton.icon(
                    onPressed: () async {
                      final img = await _pickPhoto();
                      if (img != null) change(() => _bg.photo = img);
                    },
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Pilih Foto'),
                  ),
                  const SizedBox(width: 8),
                  if (_bg.photo != null)
                    OutlinedButton.icon(
                      onPressed: () => change(() => _bg.photo = null),
                      icon: const Icon(Icons.hide_image_outlined),
                      label: const Text('Hapus Foto'),
                    ),
                ]),
                if (_bg.photo != null)
                  Row(children: [
                    const Text('Kejelasan'),
                    Expanded(
                      child: Slider(
                        value: _bg.photoOpacity,
                        min: 0.1,
                        max: 1,
                        onChanged: (v) {
                          _bg.photoOpacity = v;
                          _bgVer++;
                          _repaint.value++;
                          setS(() {});
                        },
                      ),
                    ),
                  ]),
              ],
            ),
          ),
        );
      }),
    );
  }

  Future<ui.Image?> _pickPhoto() async {
    try {
      final bytes = await Native.pickImage();
      if (bytes == null) return null;
      final codec = await ui.instantiateImageCodec(bytes);
      return (await codec.getNextFrame()).image;
    } catch (e) {
      _toast('Gagal membuka foto: $e');
      return null;
    }
  }

  // ================= hapus semua, simpan, keluar =================
  Future<void> _clearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus semua gambar?'),
        content: const Text('Tenang, masih bisa dibatalkan dengan tombol Undo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    _pushUndo();
    _elements = [];
    _selected = null;
    _elChanged();
    setState(() {});
  }

  Future<void> _export() async {
    final cs = _cs;
    if (cs == null) return;
    setState(() => _selected = null);
    _setBusy(true, 'Menyimpan gambar...');
    try {
      final sc = math.min(3.0, 2400 / math.max(cs.width, cs.height));
      final img = await renderSceneImage(cs, _bg, _elements, sc);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bd == null) throw Exception('gagal membuat gambar');
      final now = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final name =
          'CeceDrawing_${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}${two(now.second)}';
      final uri = await Native.saveJpg(bd.buffer.asUint8List(), name);
      if (!mounted) return;
      _setBusy(false);
      _dirty = false;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Text('🎉', style: TextStyle(fontSize: 48)),
          title: const Text('Hebat! Gambar tersimpan', textAlign: TextAlign.center),
          content: Text('File $name.jpg tersimpan di Galeri\n(folder Pictures/Cece Drawing).',
              textAlign: TextAlign.center),
          actions: [
            if (uri != null)
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Native.share(uri);
                },
                icon: const Icon(Icons.share),
                label: const Text('Bagikan'),
              ),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
          ],
        ),
      );
    } on PlatformException catch (e) {
      _toast(e.code == 'PERM'
          ? 'Izinkan akses penyimpanan, lalu tekan Simpan lagi.'
          : 'Gagal menyimpan: ${e.message}');
    } catch (e) {
      _toast('Gagal menyimpan: $e');
    } finally {
      if (mounted && _busy) _setBusy(false);
    }
  }

  Future<bool> _confirmExit() async {
    if (!_dirty || _elements.isEmpty) return true;
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gambar belum disimpan'),
        content: const Text('Simpan dulu sebelum keluar?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'exit'), child: const Text('Keluar saja')),
          TextButton(onPressed: () => Navigator.pop(ctx, 'stay'), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'save'), child: const Text('Simpan')),
        ],
      ),
    );
    if (r == 'save') {
      await _export();
      return false;
    }
    return r == 'exit';
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(m),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 2),
    ));
  }

  void _selectTool(Tool t) {
    if (t == Tool.sticker) {
      _openStickers();
      return;
    }
    if (t == Tool.picker && _tool != Tool.picker) _toolBeforePicker = _tool;
    setState(() {
      _tool = t;
      if (t != Tool.move && t != Tool.text) _selected = null;
    });
    _repaint.value++;
    if (t == Tool.text) _toast('Ketuk kertas untuk menulis');
    if (t == Tool.fill) _toast('Ketuk area yang mau diwarnai');
    if (t == Tool.picker) _toast('Ketuk gambar untuk mengambil warnanya');
  }

  Future<void> _chooseSym() async {
    final s = await showModalBottomSheet<Sym>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Simetri Ajaib ✨', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const Text('Goresanmu otomatis digandakan seperti cermin.'),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in _symNames.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: _sym == e.key,
                    onSelected: (_) => Navigator.pop(ctx, e.key),
                  ),
              ]),
            ],
          ),
        ),
      ),
    );
    if (s != null) {
      setState(() => _sym = s);
      _repaint.value++;
    }
  }

  // ================= UI =================
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 720;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmExit()) nav.pop();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFEDEFFF),
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  _topBar(wide),
                  Expanded(
                    child: wide
                        ? Row(children: [_toolRail(), Expanded(child: _canvasArea()), _sidePanel()])
                        : _canvasArea(),
                  ),
                  if (!wide) _bottomPanel(),
                  const CreditRibbon(),
                ],
              ),
              if (_busy)
                Positioned.fill(
                  child: Container(
                    color: Colors.black26,
                    alignment: Alignment.center,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const CircularProgressIndicator(),
                          const SizedBox(width: 16),
                          Text(_busyText, style: const TextStyle(fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _barBtn(IconData icon, String tip, VoidCallback? onTap, {bool active = false}) {
    return IconButton(
      tooltip: tip,
      onPressed: onTap,
      icon: Icon(icon),
      visualDensity: VisualDensity.compact,
      color: Colors.white,
      disabledColor: Colors.white38,
      style: active ? IconButton.styleFrom(backgroundColor: Colors.white24) : null,
    );
  }

  Widget _topBar(bool wide) {
    final title = widget.userName.isEmpty ? 'Cece Drawing' : 'Hai, ${widget.userName}!';
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [kPink, kPurple, kBlue]),
      ),
      child: Row(
        children: [
          _barBtn(Icons.arrow_back_rounded, 'Kembali', () async {
            final nav = Navigator.of(context);
            if (await _confirmExit()) nav.pop();
          }),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/icon.png', width: 34, height: 34),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(title,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
          ),
          _barBtn(Icons.undo_rounded, 'Undo', _undo.isEmpty ? null : _doUndo),
          _barBtn(Icons.redo_rounded, 'Redo', _redo.isEmpty ? null : _doRedo),
          _barBtn(Icons.auto_awesome, 'Simetri: ${_symNames[_sym]}', _chooseSym, active: _sym != Sym.none),
          if (wide) ...[
            _barBtn(Icons.wallpaper, 'Kertas & latar', _openBackground),
            _barBtn(Icons.delete_sweep_outlined, 'Hapus semua', _clearAll),
          ] else
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: Colors.white),
              onSelected: (v) {
                if (v == 'bg') _openBackground();
                if (v == 'clear') _clearAll();
              },
              itemBuilder: (ctx) => const [
                PopupMenuItem(value: 'bg', child: ListTile(leading: Icon(Icons.wallpaper), title: Text('Kertas & latar'))),
                PopupMenuItem(
                    value: 'clear', child: ListTile(leading: Icon(Icons.delete_sweep_outlined), title: Text('Hapus semua'))),
              ],
            ),
          const SizedBox(width: 4),
          wide
              ? FilledButton.icon(
                  onPressed: _export,
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: kPink),
                  icon: const Icon(Icons.save_alt),
                  label: const Text('Simpan JPG', style: TextStyle(fontWeight: FontWeight.w800)),
                )
              : IconButton.filled(
                  onPressed: _export,
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Simpan JPG',
                  style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: kPink),
                  icon: const Icon(Icons.save_alt),
                ),
          const SizedBox(width: 6),
        ],
      ),
    );
  }

  Widget _canvasArea() {
    return LayoutBuilder(builder: (ctx, bc) {
      _area = Size(bc.maxWidth, bc.maxHeight);
      _cs ??= Size(math.max(200.0, bc.maxWidth - 24).floorToDouble(), math.max(200.0, bc.maxHeight - 24).floorToDouble());
      return ClipRect(
        child: Stack(
          children: [
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _onDown,
                onPointerMove: _onMove,
                onPointerUp: (e) => _onUp(e),
                onPointerCancel: (e) => _onUp(e, cancel: true),
                child: CustomPaint(
                  size: _area,
                  painter: _BoardPainter(this),
                ),
              ),
            ),
            Positioned(right: 8, bottom: 8, child: _viewControls()),
          ],
        ),
      );
    });
  }

  /// Tombol putar & perbesar kertas gambar.
  Widget _viewControls() {
    Widget btn(IconData icon, String tip, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.all(2),
          child: Material(
            color: Colors.white,
            shape: const CircleBorder(),
            elevation: 2,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Tooltip(
                message: tip,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(icon, size: 22, color: kPurple),
                ),
              ),
            ),
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (_zoomShown)
          ValueListenableBuilder<int>(
            valueListenable: _repaint,
            builder: (ctx, _, __) => Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)),
              child: Text('${(_zoom * 100).round()}%  ·  ${(_viewRot * 180 / math.pi).round()}°',
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          ),
        btn(Icons.zoom_in, 'Perbesar', () => _setViewAroundCenter(_viewRot, _zoom * 1.25)),
        btn(Icons.zoom_out, 'Perkecil', () => _setViewAroundCenter(_viewRot, _zoom / 1.25)),
        btn(Icons.rotate_left, 'Putar ke kiri', () => _setViewAroundCenter(_viewRot - math.pi / 2, _zoom)),
        btn(Icons.rotate_right, 'Putar ke kanan', () => _setViewAroundCenter(_viewRot + math.pi / 2, _zoom)),
        if (_zoomShown) btn(Icons.fit_screen, 'Kembali normal', _resetZoom),
      ],
    );
  }

  // ---------- panel alat ----------
  Widget _toolButton(_ToolInfo t, {bool vertical = false}) {
    final sel = _tool == t.tool;
    return Padding(
      padding: const EdgeInsets.all(3),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _selectTool(t.tool),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: vertical ? 70 : 64,
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            gradient: sel ? const LinearGradient(colors: [kPink, kPurple]) : null,
            color: sel ? null : Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: sel ? const [BoxShadow(color: Color(0x55FF4F9A), blurRadius: 8, offset: Offset(0, 3))] : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: sel ? 1.15 : 1,
                duration: const Duration(milliseconds: 180),
                child: Icon(t.icon, color: sel ? Colors.white : const Color(0xFF5B4B8A), size: 24),
              ),
              const SizedBox(height: 2),
              Text(t.label,
                  style: TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w800, color: sel ? Colors.white : const Color(0xFF5B4B8A))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolRail() {
    return Container(
      width: 84,
      color: const Color(0xFFF7F5FF),
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 6),
        children: [for (final t in _tools) Center(child: _toolButton(t, vertical: true))],
      ),
    );
  }

  Widget _colorDot(Color c, {double size = 34}) {
    final sel = _color.toARGB32() == c.toARGB32();
    return GestureDetector(
      onTap: () => _setColor(c),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.all(3),
        width: sel ? size + 6 : size,
        height: sel ? size + 6 : size,
        decoration: BoxDecoration(
          color: c,
          shape: BoxShape.circle,
          border: Border.all(color: sel ? kPurple : Colors.black12, width: sel ? 3 : 1.5),
        ),
      ),
    );
  }

  Widget _currentColorButton() {
    return GestureDetector(
      onTap: _openColorDialog,
      child: Container(
        width: 46,
        height: 46,
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.all(3),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: SweepGradient(colors: [
            Colors.red,
            Colors.orange,
            Colors.yellow,
            Colors.green,
            Colors.cyan,
            Colors.blue,
            Colors.purple,
            Colors.red,
          ]),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: _color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
          ),
          child: const Icon(Icons.palette, size: 18, color: Colors.white70),
        ),
      ),
    );
  }

  Widget _sizeSlider() {
    final eraser = _tool == Tool.eraser;
    return Row(
      children: [
        const SizedBox(width: 8),
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          child: Container(
            width: (_width * (eraser ? 2 : 1)).clamp(3.0, 34.0),
            height: (_width * (eraser ? 2 : 1)).clamp(3.0, 34.0),
            decoration: BoxDecoration(
              color: eraser ? Colors.white : _color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black26),
            ),
          ),
        ),
        Expanded(
          child: Slider(
            value: _width,
            min: 1,
            max: 60,
            label: _width.round().toString(),
            onChanged: (v) => setState(() => _width = v),
          ),
        ),
        SizedBox(width: 30, child: Text('${_width.round()}', style: const TextStyle(fontWeight: FontWeight.w800))),
      ],
    );
  }

  Widget _shapeChooser() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(children: [
        for (final k in ShapeKind.values)
          Padding(
            padding: const EdgeInsets.all(3),
            child: ChoiceChip(
              showCheckmark: false,
              label: k == ShapeKind.diamond
                  ? Transform.rotate(angle: math.pi / 4, child: Icon(_shapeIcons[k], size: 20))
                  : Icon(_shapeIcons[k], size: 22),
              selected: _shape == k,
              onSelected: (_) => setState(() => _shape = k),
            ),
          ),
        const SizedBox(width: 6),
        FilterChip(
          label: const Text('Isi penuh'),
          selected: _shapeFilled,
          onSelected: (v) => setState(() => _shapeFilled = v),
        ),
      ]),
    );
  }

  Widget _objectControls() {
    final o = _selected!;
    final isText = o.kind == ObjKind.text || o.kind == ObjKind.label;
    final maxSize = isText ? 300.0 : 1000.0;
    final minSize = isText ? 8.0 : 16.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            const SizedBox(width: 6),
            if (isText) _miniBtn(Icons.edit, 'Ubah', () => _objAction('edit')),
            _miniBtn(Icons.flip, 'Balik', () => _objAction('flip')),
            _miniBtn(Icons.content_copy, 'Gandakan', () => _objAction('dup')),
            _miniBtn(Icons.flip_to_front, 'Depan', () => _objAction('front')),
            _miniBtn(Icons.delete_outline, 'Buang', () => _objAction('delete')),
            _miniBtn(Icons.check_circle, 'Selesai', () => _objAction('done')),
          ]),
        ),
        Row(children: [
          const Padding(padding: EdgeInsets.only(left: 10), child: Icon(Icons.photo_size_select_large, size: 20)),
          Expanded(
            child: Slider(
              value: o.size.clamp(minSize, maxSize),
              min: minSize,
              max: maxSize,
              onChangeStart: (_) => _pushUndo(),
              onChanged: (v) {
                o.size = v;
                _elChanged();
                setState(() {});
              },
            ),
          ),
          const Icon(Icons.rotate_right, size: 20),
          Expanded(
            child: Slider(
              value: _normAngle(o.rotation),
              min: -math.pi,
              max: math.pi,
              onChangeStart: (_) => _pushUndo(),
              onChanged: (v) {
                o.rotation = v;
                _elChanged();
                setState(() {});
              },
            ),
          ),
        ]),
      ],
    );
  }

  double _normAngle(double a) {
    var x = a % (2 * math.pi);
    if (x > math.pi) x -= 2 * math.pi;
    if (x < -math.pi) x += 2 * math.pi;
    return x;
  }

  Widget _miniBtn(IconData icon, String label, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
      child: ActionChip(
        avatar: Icon(icon, size: 18, color: kPurple),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        onPressed: onTap,
      ),
    );
  }

  Widget _contextOptions() {
    if (_selected != null) return _objectControls();
    if (_tool == Tool.shape) {
      return Column(mainAxisSize: MainAxisSize.min, children: [_shapeChooser(), _sizeSlider()]);
    }
    if (isFreehand(_tool)) return _sizeSlider();
    String hint;
    switch (_tool) {
      case Tool.fill:
        hint = '🪣 Ketuk area tertutup untuk mewarnai';
      case Tool.text:
        hint = '🔤 Ketuk kertas untuk menulis, ketuk teks untuk memilih';
      case Tool.picker:
        hint = '💧 Ketuk gambar untuk mengambil warna';
      case Tool.move:
        hint = '✋ Geser stiker/teks. Dua jari = besar-kecil & putar';
      default:
        hint = '';
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Text(hint, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF5B4B8A))),
    );
  }

  Widget _bottomPanel() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 12, offset: Offset(0, -2))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(duration: const Duration(milliseconds: 200), child: _contextOptions()),
          SizedBox(
            height: 52,
            child: Row(children: [
              const SizedBox(width: 8),
              _currentColorButton(),
              Expanded(
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final c in _recent) _colorDot(c, size: 30),
                    if (_recent.isNotEmpty) const VerticalDivider(width: 10, indent: 10, endIndent: 10),
                    for (final c in kPalette) _colorDot(c, size: 30),
                  ],
                ),
              ),
            ]),
          ),
          Container(
            height: 72,
            color: const Color(0xFFF7F5FF),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              children: [for (final t in _tools) _toolButton(t)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidePanel() {
    Widget card(String title, Widget child) => Card(
          margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF5B4B8A))),
              const SizedBox(height: 6),
              child,
            ]),
          ),
        );
    return Container(
      width: 300,
      color: const Color(0xFFF7F5FF),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          card(
            _selected != null ? 'Stiker / Teks terpilih' : 'Pengaturan alat',
            _contextOptions(),
          ),
          card(
            'Warna',
            Column(children: [
              HsvPicker(color: _color, onChanged: _setColor, svHeight: 150),
              Wrap(children: [
                for (final c in _recent) _colorDot(c, size: 28),
              ]),
              const Divider(),
              Wrap(children: [for (final c in kPalette) _colorDot(c, size: 28)]),
            ]),
          ),
          card(
            'Simetri ajaib ✨',
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in _symNames.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: _sym == e.key,
                  onSelected: (_) {
                    setState(() => _sym = e.key);
                    _repaint.value++;
                  },
                ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.s) : super(repaint: s._repaint);
  final _DrawingPageState s;

  @override
  void paint(Canvas canvas, Size size) {
    final cs = s._cs;
    if (cs == null || s._area.isEmpty) return;
    final scale = s._scale;
    final ac = s._areaCenter + s._pan;
    canvas.save();
    canvas.translate(ac.dx, ac.dy);
    canvas.rotate(s._viewRot);
    canvas.scale(scale);
    canvas.translate(-cs.width / 2, -cs.height / 2);
    final r = Offset.zero & cs;
    canvas.drawRRect(
        RRect.fromRectAndRadius(r.shift(Offset(0, 4 / scale)), Radius.circular(6 / scale)),
        Paint()
          ..color = const Color(0x33000000)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 / scale));
    canvas.save();
    canvas.clipRect(r);
    canvas.drawPicture(s._bgPicture);
    canvas.saveLayer(r, Paint());
    canvas.drawPicture(s._elPicture);
    final cur = s._current;
    if (cur != null) drawElement(canvas, cur);
    canvas.restore();
    _guides(canvas, cs, scale);
    canvas.restore();
    final sel = s._selected;
    if (sel != null && s._elements.contains(sel)) drawSelection(canvas, sel, scale);
    canvas.restore();
  }

  void _guides(Canvas c, Size cs, double scale) {
    if (s._sym == Sym.none) return;
    if (!(isFreehand(s._tool) || s._tool == Tool.shape)) return;
    final p = Paint()
      ..color = const Color(0x557A5CFF)
      ..strokeWidth = 1.5 / scale;
    final ctr = cs.center(Offset.zero);
    final len = cs.longestSide;
    switch (s._sym) {
      case Sym.mirrorX:
        c.drawLine(Offset(ctr.dx, 0), Offset(ctr.dx, cs.height), p);
      case Sym.mirrorY:
        c.drawLine(Offset(0, ctr.dy), Offset(cs.width, ctr.dy), p);
      case Sym.quad:
        c.drawLine(Offset(ctr.dx, 0), Offset(ctr.dx, cs.height), p);
        c.drawLine(Offset(0, ctr.dy), Offset(cs.width, ctr.dy), p);
      case Sym.radial6:
      case Sym.kaleido12:
        for (var k = 0; k < 6; k++) {
          final a = -math.pi / 2 + k * math.pi / 3;
          c.drawLine(ctr, ctr + Offset(math.cos(a), math.sin(a)) * len, p);
        }
      case Sym.none:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
