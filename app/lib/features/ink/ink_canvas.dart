import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

// S6 Lite optimized vector ink
// File: assets/2026/08/30/<id>.ink.json {version:1, strokes:[{points:[[x,y,pressure]], color:"#000", width:2.1}], size:[w,h]}

class InkStroke {
  final List<Offset> points;
  final List<double> pressures;
  final Color color;
  final double width;
  InkStroke({required this.points, required this.pressures, this.color = const Color(0xFF000000), this.width = 2.5});

  Map<String, dynamic> toJson() => {
        'points': [for (int i = 0; i < points.length; i++) [points[i].dx, points[i].dy, pressures[i]]],
        'color': '#${color.value.toRadixString(16).padLeft(8, '0')}',
        'width': width,
      };

  factory InkStroke.fromJson(Map<String, dynamic> j) {
    final pts = (j['points'] as List).map((e) => e as List).toList();
    return InkStroke(
      points: [for (final a in pts) Offset((a[0] as num).toDouble(), (a[1] as num).toDouble())],
      pressures: [for (final a in pts) (a.length > 2 ? (a[2] as num).toDouble() : 1.0)],
      width: (j['width'] as num?)?.toDouble() ?? 2.5,
      color: Color(int.parse((j['color'] as String).replaceFirst('#', '0x'))),
    );
  }
}

class InkDocument {
  final List<InkStroke> strokes;
  final Size size;
  const InkDocument({this.strokes = const [], this.size = const Size(1600, 2560)});
  Map<String, dynamic> toJson() => {'version': 1, 'size': [size.width, size.height], 'strokes': strokes.map((s) => s.toJson()).toList()};
  factory InkDocument.fromJson(Map<String, dynamic> j) {
    final sz = j['size'] as List?;
    return InkDocument(
      size: sz != null ? Size((sz[0] as num).toDouble(), (sz[1] as num).toDouble()) : const Size(1600, 2560),
      strokes: ((j['strokes'] as List?) ?? []).map((e) => InkStroke.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
    );
  }

  Future<String> save(String vaultPath, String baseName) async {
    final rel = 'assets/${DateTime.now().year}/${DateTime.now().month.toString().padLeft(2, '0')}/${baseName}.ink.json';
    final f = File(p.join(vaultPath, rel));
    await f.parent.create(recursive: true);
    await f.writeAsString(jsonEncode(toJson()));
    return rel;
  }

  static Future<InkDocument?> load(String vaultPath, String rel) async {
    final f = File(p.join(vaultPath, rel));
    if (!await f.exists()) return null;
    try {
      return InkDocument.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}

// S6 Lite: Wacom EMR, 4096 pressure, S Pen side button = eraser, tilt not exposed reliably.
// Power: isolate canvas repaint via RepaintBoundary, coalesce pointer moves, avoid setState per point via ticker.
class InkCanvas extends StatefulWidget {
  final InkDocument initial;
  final ValueChanged<InkDocument> onChanged;
  final bool eraser;
  final Color penColor;
  final double penWidth;
  final bool readOnly;
  const InkCanvas({super.key, required this.initial, required this.onChanged, this.eraser = false, this.penColor = const Color(0xFF000000), this.penWidth = 2.5, this.readOnly = false});

  @override
  State<InkCanvas> createState() => _InkCanvasState();
}

class _InkCanvasState extends State<InkCanvas> {
  late InkDocument doc;
  List<Offset> curPts = [];
  List<double> curPress = [];
  bool _stylusActive = false;
  bool _scheduled = false;
  Offset? _hoverPos;
  // pen vs eraser via S Pen button: when secondary button held, eraser
  bool _buttonEraser = false;
  int _lastTouchRejectMs = 0;

  @override
  void initState() {
    super.initState();
    doc = widget.initial;
  }

  @override
  void didUpdateWidget(covariant InkCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initial != widget.initial) doc = widget.initial;
  }

  void _scheduleRepaint() {
    if (_scheduled) return;
    _scheduled = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _scheduled = false;
      if (mounted) setState(() {});
    });
  }

  void _onDown(PointerDownEvent e) {
    if (widget.readOnly) return;
    // Samsung Notes palm rejection: ignore touch for 400ms after stylus, and while stylus active
    final now = DateTime.now().millisecondsSinceEpoch;
    if (e.kind == PointerDeviceKind.touch && (_stylusActive || now - _lastTouchRejectMs < 400)) return;
    if (e.kind == PointerDeviceKind.stylus) {
      _stylusActive = true;
      _lastTouchRejectMs = now;
    }
    // S Pen button: kSecondaryButton (2) or stylus button bit 0x20
    _buttonEraser = (e.buttons & kSecondaryMouseButton) != 0 || (e.buttons & 0x20) != 0;
    curPts = [e.localPosition];
    double p = e.pressure;
    // S6 Lite reports 0-1; some devices report 0 when finger; clamp sensibly
    if (p == 0) p = e.kind == PointerDeviceKind.stylus ? 0.5 : 1.0;
    p = p.clamp(0.08, 1.0);
    curPress = [p < 0.05 ? 0.25 : p];
    if (_buttonEraser) HapticFeedback.lightImpact();
    _scheduleRepaint();
  }

  void _onMove(PointerMoveEvent e) {
    if (widget.readOnly) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (e.kind == PointerDeviceKind.touch && (_stylusActive || now - _lastTouchRejectMs < 400)) return;
    curPts.add(e.localPosition);
    double p = e.pressure;
    if (p == 0) p = e.kind == PointerDeviceKind.stylus ? 0.5 : 1.0;
    p = p.clamp(0.05, 1.0);
    curPress.add(p < 0.05 ? 0.25 : p);
    _scheduleRepaint();
  }

  void _onUp(PointerUpEvent e) {
    if (curPts.length < 2) {
      // dot — Samsung Notes: single tap draws circle
      if (curPts.length == 1) {
        curPts.add(curPts.first + const Offset(0.8, 0.8));
        curPress.add(curPress.first);
      } else {
        curPts = [];
        curPress = [];
        if (e.kind == PointerDeviceKind.stylus) _stylusActive = false;
        return;
      }
    }
    final isEraser = widget.eraser || _buttonEraser;
    if (isEraser) {
      // Samsung Notes eraser: swipe erases any stroke intersecting path, not just last point
      final erased = <InkStroke>[];
      for (final s in doc.strokes) {
        bool hit = false;
        for (final pt in curPts) {
          if (_hit(s, pt, isStylus: e.kind == PointerDeviceKind.stylus)) { hit = true; break; }
        }
        if (!hit) erased.add(s);
      }
      if (erased.length != doc.strokes.length) HapticFeedback.lightImpact();
      doc = InkDocument(strokes: erased, size: doc.size);
    } else {
      final filtered = _coalesce(curPts, curPress, isStylus: e.kind == PointerDeviceKind.stylus);
      doc = InkDocument(strokes: [...doc.strokes, InkStroke(points: filtered.points, pressures: filtered.pressures, color: widget.penColor, width: widget.penWidth)], size: doc.size);
    }
    curPts = [];
    curPress = [];
    _buttonEraser = false;
    if (e.kind == PointerDeviceKind.stylus) {
      _lastTouchRejectMs = DateTime.now().millisecondsSinceEpoch;
      Future.delayed(const Duration(milliseconds: 450), () => _stylusActive = false);
    }
    widget.onChanged(doc);
    setState(() {});
  }

  // Coalesce: adaptive threshold — stylus needs finer, finger coarser to save power
  ({List<Offset> points, List<double> pressures}) _coalesce(List<Offset> pts, List<double> prs, {bool isStylus = false}) {
    if (pts.length < 8) return (points: pts, pressures: prs);
    final thresh = isStylus ? 1.0 : 1.8;
    final threshSq = thresh * thresh;
    final outPts = <Offset>[pts.first];
    final outPrs = <double>[prs.first];
    for (int i = 1; i < pts.length; i++) {
      if ((pts[i] - outPts.last).distanceSquared < threshSq) continue;
      outPts.add(pts[i]);
      outPrs.add(prs[i]);
    }
    return (points: outPts, pressures: outPrs);
  }

  bool _hit(InkStroke s, Offset p, {bool isStylus = false}) {
    // Samsung Notes: finger eraser 34dp, stylus 22dp; button-eraser 26dp
    final radius = isStylus ? 22.0 : 34.0;
    for (final pt in s.points) {
      if ((pt - p).distance < radius) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // RepaintBoundary isolates canvas — 120Hz S Pen on Tab S8 needs minimal rebuild
    return RepaintBoundary(
      child: MouseRegion(
        onHover: (e) {
          if (e.kind == PointerDeviceKind.stylus || e.kind == PointerDeviceKind.invertedStylus) {
            setState(() => _hoverPos = e.localPosition);
          }
        },
        onExit: (_) => setState(() => _hoverPos = null),
        child: Listener(
          onPointerDown: _onDown,
          onPointerMove: _onMove,
          onPointerUp: _onUp,
          onPointerHover: (e) {
            if (e.kind == PointerDeviceKind.stylus) setState(() => _hoverPos = e.localPosition);
          },
          onPointerCancel: (e) {
            curPts = [];
            curPress = [];
            _stylusActive = false;
            _hoverPos = null;
          },
          child: Stack(children: [
            CustomPaint(
              painter: _InkPainter(doc, curPts, curPress, widget.penColor, widget.penWidth),
              size: widget.initial.size,
              isComplex: true,
              willChange: curPts.isNotEmpty,
            ),
            if (_hoverPos != null && !_stylusActive && curPts.isEmpty)
              Positioned(
                left: _hoverPos!.dx - 8,
                top: _hoverPos!.dy - 8,
                child: IgnorePointer(
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: widget.penColor.withValues(alpha: 0.6), width: 1.2),
                      color: widget.penColor.withValues(alpha: 0.12),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _InkPainter extends CustomPainter {
  final InkDocument doc;
  final List<Offset> cur;
  final List<double> press;
  final Color penColor;
  final double penWidth;
  _InkPainter(this.doc, this.cur, this.press, this.penColor, this.penWidth);

  @override
  void paint(Canvas canvas, Size size) {
    // Paper background — single fill, not per frame image
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    // Subtle dots grid for writing guidance (low cost)
    _drawGrid(canvas, size);
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final s in doc.strokes) {
      if (s.points.length < 2) continue;
      // Use simple stroke for power — perfect_freehand is CPU heavy; we draw polyline with pressure-modulated width via variable strokeWidth
      // For S Pen, simulate pressure via width
      if (s.points.length == 2) {
        canvas.drawLine(s.points[0], s.points[1], Paint()..color = s.color..strokeWidth = s.width * (s.pressures[0] * 0.6 + 0.4)..strokeCap = StrokeCap.round);
        continue;
      }
      final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
      for (int i = 1; i < s.points.length; i++) {
        final p0 = s.points[i - 1];
        final p1 = s.points[i];
        // quadratic for smoothing
        final mid = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
        if (i == 1) {
          path.lineTo(mid.dx, mid.dy);
        } else {
          path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
        }
      }
      // Use s.width modulated by avg pressure
      final avgP = s.pressures.reduce((a, b) => a + b) / s.pressures.length;
      paint.color = s.color;
      // Convert to stroke via drawPath with stroke style — cheaper than getStroke outline
      canvas.drawPath(path, paint..style = PaintingStyle.stroke..strokeWidth = s.width * (0.5 + avgP * 0.8)..color = s.color);
    }
    if (cur.length > 1) {
      final path = Path()..moveTo(cur.first.dx, cur.first.dy);
      for (int i = 1; i < cur.length; i++) {
        final p0 = cur[i - 1];
        final p1 = cur[i];
        final mid = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
        if (i == 1) {
          path.lineTo(mid.dx, mid.dy);
        } else {
          path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
        }
      }
      canvas.drawPath(path, Paint()..color = penColor..style = PaintingStyle.stroke..strokeWidth = penWidth * 2..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
    }
  }

  void _drawGrid(Canvas canvas, Size size) {
    // Light dots every 24px — cheap, helps handwriting alignment
    final dotPaint = Paint()..color = const Color(0x0A000000)..style = PaintingStyle.fill;
    for (double y = 24; y < size.height; y += 24) {
      for (double x = 24; x < size.width; x += 24) {
        canvas.drawCircle(Offset(x, y), 0.7, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _InkPainter old) => old.doc != doc || old.cur != cur || old.penColor != penColor;
}

// Export to PNG for OCR — always ≥840w for ML Kit/Tesseract, scale small docs 2×
Future<String?> exportInkPng(InkDocument doc, String vaultPath, String baseName) async {
  try {
    // Canonical render size — ensure OCR gets ≥ 1000px width even if doc is phone-sized
    final scale = doc.size.width < 840 ? (840 / doc.size.width) : 1.0;
    final renderW = (doc.size.width * scale).toInt();
    final renderH = (doc.size.height * scale).toInt();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, renderW.toDouble(), renderH.toDouble()));
    canvas.scale(scale);
    _InkPainter(doc, const [], const [], Colors.black, 2.5).paint(canvas, doc.size);
    final pic = recorder.endRecording();
    final img = await pic.toImage(renderW, renderH);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) return null;
    final rel = 'assets/${DateTime.now().year}/${DateTime.now().month.toString().padLeft(2, '0')}/${baseName}.png';
    final f = File(p.join(vaultPath, rel));
    await f.parent.create(recursive: true);
    await f.writeAsBytes(bytes.buffer.asUint8List());
    return rel;
  } catch (_) {
    return null;
  }
}
