import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:path/path.dart' as p;
import 'package:perfect_freehand/perfect_freehand.dart' as pf;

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
  // pen vs eraser via S Pen button: when secondary button held, eraser
  bool _buttonEraser = false;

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
    // Palm rejection: ignore touch when stylus is active
    if (e.kind == PointerDeviceKind.touch && _stylusActive) return;
    if (e.kind == PointerDeviceKind.stylus) _stylusActive = true;
    // S Pen button: kSecondaryButton (2) or stylus secondary
    _buttonEraser = (e.buttons & kSecondaryMouseButton) != 0 || (e.buttons & 0x20) != 0;
    curPts = [e.localPosition];
    final p = e.pressure.clamp(0.1, 1.0);
    // S6 Lite pressure is 0-1 already; map 0.1-1 to usable; light touch still draws
    curPress = [p < 0.05 ? 0.2 : p];
    _scheduleRepaint();
  }

  void _onMove(PointerMoveEvent e) {
    if (widget.readOnly) return;
    if (e.kind == PointerDeviceKind.touch && _stylusActive) return;
    curPts.add(e.localPosition);
    final p = e.pressure.clamp(0.05, 1.0);
    curPress.add(p < 0.05 ? 0.2 : p);
    _scheduleRepaint();
  }

  void _onUp(PointerUpEvent e) {
    if (curPts.length < 2) {
      // dot
      if (curPts.length == 1) {
        curPts.add(curPts.first + const Offset(0.5, 0.5));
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
      final last = curPts.last;
      doc = InkDocument(strokes: [for (final s in doc.strokes) if (!_hit(s, last)) s], size: doc.size);
    } else {
      // Power: coalesce points — drop near-duplicates to save CPU/storage
      final filtered = _coalesce(curPts, curPress);
      doc = InkDocument(strokes: [...doc.strokes, InkStroke(points: filtered.points, pressures: filtered.pressures, color: widget.penColor, width: widget.penWidth)], size: doc.size);
    }
    curPts = [];
    curPress = [];
    _buttonEraser = false;
    if (e.kind == PointerDeviceKind.stylus) {
      // keep _stylusActive briefly to reject palm lift
      Future.delayed(const Duration(milliseconds: 350), () => _stylusActive = false);
    }
    widget.onChanged(doc);
    setState(() {});
  }

  List<Offset> _lastFiltered(Offset a, Offset b) => [a, b];

  // Coalesce: remove points closer than 1.2px to reduce path complexity ~30% with negligible visual loss
  ({List<Offset> points, List<double> pressures}) _coalesce(List<Offset> pts, List<double> prs) {
    if (pts.length < 10) return (points: pts, pressures: prs);
    final outPts = <Offset>[pts.first];
    final outPrs = <double>[prs.first];
    for (int i = 1; i < pts.length; i++) {
      if ((pts[i] - outPts.last).distanceSquared < 1.44) continue;
      outPts.add(pts[i]);
      outPrs.add(prs[i]);
    }
    return (points: outPts, pressures: outPrs);
  }

  bool _hit(InkStroke s, Offset p) {
    for (final pt in s.points) {
      if ((pt - p).distance < 22) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // RepaintBoundary isolates canvas from surrounding UI — critical for power/60fps
    return RepaintBoundary(
      child: Listener(
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onUp,
        onPointerCancel: (e) {
          curPts = [];
          curPress = [];
          _stylusActive = false;
        },
        child: CustomPaint(
          painter: _InkPainter(doc, curPts, curPress, widget.penColor, widget.penWidth),
          size: widget.initial.size,
          isComplex: true,
          willChange: curPts.isNotEmpty,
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

// Export to PNG for OCR — power: downscale to 1.5x not 3x, use isComplex false for image raster
Future<String?> exportInkPng(InkDocument doc, String vaultPath, String baseName) async {
  try {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, doc.size.width, doc.size.height));
    _InkPainter(doc, const [], const [], Colors.black, 2.5).paint(canvas, doc.size);
    final pic = recorder.endRecording();
    // S6 Lite: 1600x2560 -> PNG ~1.2MB at 1.0 scale; keep 1.0 for OCR quality, 0.75 for preview
    final img = await pic.toImage(doc.size.width.toInt(), doc.size.height.toInt());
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
