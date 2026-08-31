import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:perfect_freehand/perfect_freehand.dart' as pf;

/// Vector ink: stores strokes as JSON, renders SVG-like, exports PNG for OCR.
/// File: assets/<id>.ink.json  {version:1, strokes:[{points:[[x,y,pressure]], color:"#000", width:2.1}], size:[w,h]}
class InkStroke {
  final List<Offset> points; // pressure encoded in separate list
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

class InkCanvas extends StatefulWidget {
  final InkDocument initial;
  final ValueChanged<InkDocument> onChanged;
  final bool eraser;
  const InkCanvas({super.key, required this.initial, required this.onChanged, this.eraser = false});

  @override
  State<InkCanvas> createState() => _InkCanvasState();
}

class _InkCanvasState extends State<InkCanvas> {
  late InkDocument doc;
  List<Offset> curPts = [];
  List<double> curPress = [];

  @override
  void initState() {
    super.initState();
    doc = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanStart: (d) {
        curPts = [d.localPosition];
        curPress = [0.6];
      },
      onPanUpdate: (d) {
        setState(() {
          curPts.add(d.localPosition);
          curPress.add(0.6);
        });
      },
      onPanEnd: (_) {
        if (curPts.length < 2) return;
        if (widget.eraser) {
          // simple eraser: remove strokes near last point
          final last = curPts.last;
          doc = InkDocument(strokes: [for (final s in doc.strokes) if (!_hit(s, last)) s], size: doc.size);
        } else {
          doc = InkDocument(strokes: [...doc.strokes, InkStroke(points: List.from(curPts), pressures: List.from(curPress))], size: doc.size);
        }
        curPts = [];
        curPress = [];
        widget.onChanged(doc);
        setState(() {});
      },
      child: CustomPaint(
        painter: _InkPainter(doc, curPts, curPress),
        size: widget.initial.size,
      ),
    );
  }

  bool _hit(InkStroke s, Offset p) {
    for (final pt in s.points) {
      if ((pt - p).distance < 18) return true;
    }
    return false;
  }
}

class _InkPainter extends CustomPainter {
  final InkDocument doc;
  final List<Offset> cur;
  final List<double> press;
  _InkPainter(this.doc, this.cur, this.press);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final s in doc.strokes) {
      if (s.points.length < 2) continue;
      paint.color = s.color;
      paint.strokeWidth = s.width * 2;
      final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
      for (final p in s.points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
    if (cur.length > 1) {
      paint.color = Colors.black;
      paint.strokeWidth = 3;
      final path = Path()..moveTo(cur.first.dx, cur.first.dy);
      for (final p in cur.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _InkPainter old) => old.doc != doc || old.cur != cur;
}

// Export to PNG for OCR
Future<String?> exportInkPng(InkDocument doc, String vaultPath, String baseName) async {
  try {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, doc.size.width, doc.size.height));
    _InkPainter(doc, const [], const []).paint(canvas, doc.size);
    final pic = recorder.endRecording();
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
