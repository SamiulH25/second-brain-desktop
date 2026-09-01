import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/vault/vault.dart';

class GraphPage extends StatefulWidget {
  final List<VaultNote> notes;
  final void Function(String id) onSelect;
  final bool showHeader;
  const GraphPage(
      {super.key,
      required this.notes,
      required this.onSelect,
      this.showHeader = true});

  @override
  State<GraphPage> createState() => _GraphPageState();
}

class _GraphPageState extends State<GraphPage>
    with SingleTickerProviderStateMixin {
  late List<_Node> nodes;
  late List<_Edge> edges;
  late AnimationController ctrl;
  Offset pan = Offset.zero;
  double scale = 1.0;
  _Node? dragging;
  _Node? hovered;
  Offset lastPan = Offset.zero;
  bool panning = false;
  String filter = 'all';

  @override
  void initState() {
    super.initState();
    _buildGraph();
    ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 16000))
      ..repeat();
    ctrl.addListener(_tick);
    // initial pan to center
    pan = const Offset(40, 40);
  }

  @override
  void didUpdateWidget(covariant GraphPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.notes.length != widget.notes.length ||
        oldWidget.notes.map((e) => e.id).join(',') !=
            widget.notes.map((e) => e.id).join(',')) {
      _buildGraph();
    }
  }

  void _buildGraph() {
    if (widget.notes.isEmpty) {
      nodes = [];
      edges = [];
      return;
    }
    final rnd = Random(42);
    final filtered = _filteredNotes();
    // Adaptive initial layout: Samsung Notes style — compact on phone (safe for initState)
    final w = MediaQuery.maybeSizeOf(context)?.width ?? WidgetsBinding.instance.platformDispatcher.views.first.physicalSize.width / WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
    final isPhone = w < 600;
    nodes = filtered.asMap().entries.map((e) {
      final n = e.value;
      final i = e.key;
      final t = filtered.length;
      final angle = t <= 1 ? 0.0 : i / t * 2 * pi;
      final radius = (min(isPhone ? 120 : 180, 90 + t * 4)).toDouble();
      final isHand = n.isHandwritten;
      final col = isHand
          ? const Color(0xFFE8B84A)
          : n.tags.contains('physics') || n.path.contains('physics')
              ? const Color(0xFF9B8BF5)
              : n.tags.contains('handwritten')
                  ? const Color(0xFFE8B84A)
                  : const Color(0xFF5B9CF5);
      // Larger nodes on phone for finger — min 14 dp touch target
      final baseR = isPhone ? 14 : 10;
      final r = baseR + (n.links.length * 1.8).clamp(0, 10) + (isHand ? 1.5 : 0);
      // Center around 200x200 on phone, 220 on tablet; adaptive to avoid off-screen
      final cx = isPhone ? 160.0 : 220.0;
      final cy = isPhone ? 180.0 : 220.0;
      return _Node(
        id: n.id,
        title: n.title,
        color: col,
        x: cx + cos(angle) * radius + rnd.nextDouble() * 14 - 7,
        y: cy + sin(angle) * radius + rnd.nextDouble() * 14 - 7,
        r: r.toDouble(),
        isHand: isHand,
      );
    }).toList();

    edges = [];
    final idToNode = {for (final n in nodes) n.id: n};
    final titleToNode = {for (final n in nodes) n.title.toLowerCase(): n};
    for (final n in filtered) {
      for (final link in n.links) {
        final a = idToNode[n.id];
        if (a == null) continue;
        final b = idToNode[link] ??
            titleToNode[link.toLowerCase()] ??
            nodes
                .where(
                    (x) => x.title.toLowerCase().contains(link.toLowerCase()))
                .firstOrNull;
        if (b != null && a != b) {
          if (!edges
              .any((e) => (e.a == a && e.b == b) || (e.a == b && e.b == a))) {
            edges.add(_Edge(a, b));
          }
        }
      }
    }
    // tag co-occurrence edges (shared tags)
    final tagToNodes = <String, List<_Node>>{};
    for (final n in filtered) {
      final noteNode = idToNode[n.id];
      if (noteNode == null) continue;
      for (final t in n.tags) {
        tagToNodes.putIfAbsent(t, () => []).add(noteNode);
      }
    }
    for (final entry in tagToNodes.entries) {
      final list = entry.value;
      if (list.length < 2) continue;
      for (int i = 0; i < list.length; i++) {
        for (int j = i + 1; j < list.length; j++) {
          final a = list[i];
          final b = list[j];
          if (!edges.any((e) => (e.a == a && e.b == b) || (e.a == b && e.b == a))) {
            edges.add(_Edge(a, b));
          }
        }
      }
    }
  }

  List<VaultNote> _filteredNotes() {
    if (filter == 'handwritten')
      return widget.notes.where((n) => n.isHandwritten).toList();
    if (filter.startsWith('#')) {
      final tag = filter.substring(1);
      return widget.notes.where((n) => n.tags.contains(tag) || n.path.contains(tag)).toList();
    }
    if (filter == 'physics') {
      return widget.notes
          .where(
              (n) => n.tags.contains('physics') || n.path.contains('physics'))
          .toList();
    }
    if (filter.startsWith('source:')) {
      final src = filter.substring(7);
      return widget.notes.where((n) => n.frontmatter['source']?.toString().contains(src) ?? n.isHandwritten && src == 'handwritten').toList();
    }
    return widget.notes;
  }

  List<String> get availableTags {
    final counts = <String, int>{};
    for (final n in widget.notes) {
      for (final t in n.tags) counts[t] = (counts[t] ?? 0) + 1;
    }
    final sorted = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(6).map((e) => e.key).toList();
  }

  void _applyFilter(String f) {
    setState(() {
      filter = f;
      _buildGraph();
      pan = const Offset(40, 40);
      scale = 1.0;
    });
  }

  void _tick() {
    if (!mounted || dragging != null || nodes.isEmpty) return;
    // repulsion
    for (int i = 0; i < nodes.length; i++) {
      for (int j = i + 1; j < nodes.length; j++) {
        final dx = nodes[i].x - nodes[j].x;
        final dy = nodes[i].y - nodes[j].y;
        final d2 = dx * dx + dy * dy;
        if (d2 < 1) continue;
        final d = sqrt(d2);
        final f = 900 / d2 * 0.5;
        final fx = dx / d * f;
        final fy = dy / d * f;
        nodes[i].vx += fx;
        nodes[i].vy += fy;
        nodes[j].vx -= fx;
        nodes[j].vy -= fy;
      }
    }
    // spring
    for (final e in edges) {
      final dx = e.b.x - e.a.x;
      final dy = e.b.y - e.a.y;
      final d = sqrt(dx * dx + dy * dy);
      if (d < 1) continue;
      final f = (d - 140) * 0.012;
      e.a.vx += dx / d * f;
      e.a.vy += dy / d * f;
      e.b.vx -= dx / d * f;
      e.b.vy -= dy / d * f;
    }
    // center gravity + damping
    for (final n in nodes) {
      if (n == dragging) continue;
      final cx = 220, cy = 220;
      n.vx += (cx - n.x) * 0.008;
      n.vy += (cy - n.y) * 0.008;
      n.vx *= 0.86;
      n.vy *= 0.86;
      n.x += n.vx;
      n.y += n.vy;
      n.x = n.x.clamp(40, 420);
      n.y = n.y.clamp(40, 420);
    }
    setState(() {});
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.notes.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.hub_outlined, size: 36, color: Colors.grey[700]),
          const SizedBox(height: 12),
          Text('No notes to map',
              style: GoogleFonts.inter(color: Colors.grey[500], fontSize: 13)),
          Text('${widget.notes.length} notes',
              style: GoogleFonts.jetBrainsMono(
                  color: Colors.grey[600], fontSize: 11)),
        ]),
      );
    }

    final graphCanvas = LayoutBuilder(builder: (context, constraints) {
        // Handle both expanded (inside Column) and direct Scaffold body: use available size or screen size as fallback
        final cw = constraints.maxWidth.isFinite && constraints.maxWidth > 0 ? constraints.maxWidth : MediaQuery.sizeOf(context).width;
        final ch = constraints.maxHeight.isFinite && constraints.maxHeight > 0 ? constraints.maxHeight : MediaQuery.sizeOf(context).height - 120;
        final size = Size(cw, ch);
        return Container(
          width: cw,
          height: ch,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF0E0D12), Color(0xFF14131A)]),
            borderRadius: widget.showHeader ? BorderRadius.circular(16) : null,
            border: widget.showHeader
                ? Border.all(color: const Color(0xFF2A2835))
                : null,
          ),
          clipBehavior: widget.showHeader ? Clip.antiAlias : Clip.none,
          child: Stack(children: [
            // grid
            Positioned.fill(child: CustomPaint(painter: _GridPainter())),
            // graph canvas
            Positioned.fill(
              child: GestureDetector(
                onScaleStart: (d) {
                  final box = context.findRenderObject() as RenderBox?;
                  final local =
                      box?.globalToLocal(d.focalPoint) ?? d.localFocalPoint;
                  final world = (local - pan) / scale;
                  final hit = _hitTest(world);
                  if (hit != null) {
                    dragging = hit;
                  } else {
                    panning = true;
                    lastPan = d.focalPoint;
                  }
                },
                onScaleUpdate: (d) {
                  if (dragging != null) {
                    final box = context.findRenderObject() as RenderBox?;
                    final local =
                        box?.globalToLocal(d.focalPoint) ?? d.localFocalPoint;
                    final world = (local - pan) / scale;
                    dragging!.x = world.dx;
                    dragging!.y = world.dy;
                    dragging!.vx = 0;
                    dragging!.vy = 0;
                    setState(() {});
                  } else if (panning) {
                    setState(() => pan += d.focalPoint - lastPan);
                    lastPan = d.focalPoint;
                  }
                  if (d.scale != 1.0)
                    setState(() => scale = (scale * d.scale).clamp(0.5, 2.4));
                  final box = context.findRenderObject() as RenderBox?;
                  final local =
                      box?.globalToLocal(d.focalPoint) ?? d.localFocalPoint;
                  final world = (local - pan) / scale;
                  final h = _hitTest(world);
                  if (h != hovered) setState(() => hovered = h);
                },
                onScaleEnd: (_) {
                  if (dragging != null) widget.onSelect(dragging!.id);
                  dragging = null;
                  panning = false;
                },
                onTapUp: (d) {
                  final box = context.findRenderObject() as RenderBox;
                  final local = box.globalToLocal(d.globalPosition);
                  final world = (local - pan) / scale;
                  final hit = _hitTest(world);
                  if (hit != null) widget.onSelect(hit.id);
                },
                child: CustomPaint(
                  size: size,
                  painter: _GraphPainter(
                      nodes: nodes,
                      edges: edges,
                      pan: pan,
                      scale: scale,
                      hovered: hovered,
                      t: ctrl.value),
                ),
              ),
            ),
            // top toolbar — scrollable on phone like Samsung Notes, no overflow
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                        color: const Color(0xFF1E1D26),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF2A2835))),
                    child: Row(children: [
                      const Icon(Icons.hub, size: 14, color: Color(0xFF8B7FF5)),
                      const SizedBox(width: 6),
                      Text('${nodes.length} nodes · ${edges.length} links',
                          style: GoogleFonts.jetBrainsMono(
                              fontSize: 11, color: Colors.grey[400])),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  _filterChip('All', filter == 'all', () => _applyFilter('all')),
                  const SizedBox(width: 6),
                  _filterChip('Handwritten', filter == 'handwritten',
                      () => _applyFilter('handwritten')),
                  for (final tag in availableTags.take(3)) ...[
                    const SizedBox(width: 6),
                    _filterChip('#$tag', filter == '#$tag',
                        () => _applyFilter('#$tag')),
                  ],
                  const SizedBox(width: 8),
                  Container(
                    decoration: BoxDecoration(
                        color: const Color(0xFF1E1D26),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF2A2835))),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                          icon: const Icon(Icons.remove,
                              size: 16, color: Colors.grey),
                          onPressed: () => setState(
                              () => scale = (scale * 0.9).clamp(0.5, 2.4)),
                          tooltip: 'Zoom out',
                          style: IconButton.styleFrom(
                              minimumSize: const Size(36, 36))),
                      Container(
                          width: 1, height: 18, color: const Color(0xFF2A2835)),
                      IconButton(
                          icon:
                              const Icon(Icons.add, size: 16, color: Colors.grey),
                          onPressed: () => setState(
                              () => scale = (scale * 1.1).clamp(0.5, 2.4)),
                          tooltip: 'Zoom in',
                          style: IconButton.styleFrom(
                              minimumSize: const Size(36, 36))),
                      Container(
                          width: 1, height: 18, color: const Color(0xFF2A2835)),
                      IconButton(
                          icon: const Icon(Icons.center_focus_strong,
                              size: 16, color: Colors.grey),
                          onPressed: () => setState(() {
                                pan = const Offset(40, 40);
                                scale = 1.0;
                              }),
                          tooltip: 'Recenter',
                          style: IconButton.styleFrom(
                              minimumSize: const Size(36, 36))),
                    ]),
                  ),
                ]),
              ),
            ),
            if (hovered != null)
              Positioned(
                left: 12,
                top: 56,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                      color: const Color(0xFF1E1D26),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF2A2835)),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.3),
                            blurRadius: 16)
                      ]),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(hovered!.title,
                            style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white)),
                        Text(
                            hovered!.isHand
                                ? 'handwritten · ${hovered!.r.toStringAsFixed(0)}'
                                : '${hovered!.r.toStringAsFixed(0)} links',
                            style: GoogleFonts.jetBrainsMono(
                                fontSize: 10, color: Colors.grey[500])),
                      ]),
                )
                    .animate()
                    .fadeIn(duration: 120.ms)
                    .scale(begin: const Offset(0.96, 0.96)),
              ),
            Positioned(
              right: 12,
              bottom: 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                    color: const Color(0xFF1E1D26).withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF2A2835))),
                child: Text(
                    'drag → pan · scroll → zoom · drag node · tap → open',
                    style: GoogleFonts.jetBrainsMono(
                        fontSize: 10, color: Colors.grey[500])),
              ),
            ),
          ]),
        );
      });

    if (!widget.showHeader) return graphCanvas;

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: Row(children: [
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                  color: const Color(0xFF8B7FF5).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: const Color(0xFF8B7FF5).withValues(alpha: 0.2))),
              child: Row(children: [
                Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                        color: Color(0xFF8B7FF5), shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text('Map',
                    style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: Colors.white))
              ])),
          const Spacer(),
          IconButton(
              onPressed: () => Navigator.maybePop(context),
              icon: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                      color: const Color(0xFF1E1D26),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF2A2835))),
                  child:
                      const Icon(Icons.close, size: 14, color: Colors.white70)),
              tooltip: 'Close'),
        ]),
      ),
      Expanded(child: graphCanvas),
    ]);
  }

  Widget _filterChip(String label, bool sel, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
            color: sel ? const Color(0xFF8B7FF5) : const Color(0xFF1E1D26),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color:
                    sel ? const Color(0xFF8B7FF5) : const Color(0xFF2A2835))),
        child: Text(label,
            style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: sel ? Colors.white : Colors.grey[400])),
      ),
    );
  }

  _Node? _hitTest(Offset world) {
    // Samsung Notes touch: 28dp finger vs 12dp stylus — use larger 14dp padding
    final pad = MediaQuery.maybeSizeOf(context) != null && MediaQuery.sizeOf(context).width < 600 ? 14.0 : 10.0;
    for (final n in nodes) {
      final d = (Offset(n.x, n.y) - world).distance;
      if (d < n.r + pad) return n;
    }
    return null;
  }
}

class _Node {
  final String id, title;
  final Color color;
  final bool isHand;
  double x, y, r, vx = 0, vy = 0;
  _Node(
      {required this.id,
      required this.title,
      required this.color,
      required this.x,
      required this.y,
      required this.r,
      this.isHand = false});
}

class _Edge {
  final _Node a, b;
  _Edge(this.a, this.b);
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()
      ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0E0D12), Color(0xFF14131A)])
          .createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bg);
    final grid = Paint()
      ..color = const Color(0xFF1E1D26).withValues(alpha: 0.5)
      ..strokeWidth = 0.5;
    for (double x = 0; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    // subtle vignette
    final vign = Paint()
      ..color = Colors.black.withValues(alpha: 0.06)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), vign);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _GraphPainter extends CustomPainter {
  final List<_Node> nodes;
  final List<_Edge> edges;
  final Offset pan;
  final double scale;
  final _Node? hovered;
  final double t;
  _GraphPainter(
      {required this.nodes,
      required this.edges,
      required this.pan,
      required this.scale,
      required this.hovered,
      required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(pan.dx, pan.dy);
    canvas.scale(scale);

    // edges
    for (final e in edges) {
      final p1 = Offset(e.a.x, e.a.y);
      final p2 = Offset(e.b.x, e.b.y);
      final mid = Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2 - 6);
      final path = Path()
        ..moveTo(p1.dx, p1.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, p2.dx, p2.dy);
      final paint = Paint()
        ..color = Colors.grey
            .withValues(alpha: e.a == hovered || e.b == hovered ? 0.32 : 0.14)
        ..strokeWidth = e.a == hovered || e.b == hovered ? 1.6 : 1.0
        ..style = PaintingStyle.stroke;
      canvas.drawPath(path, paint);
      // midpoint dot
      canvas.drawCircle(mid, 2.0,
          Paint()..color = const Color(0xFF8B7FF5).withValues(alpha: 0.22));
    }

    for (final n in nodes) {
      final isHover = n == hovered;
      final pulse = (sin(t * 2 * pi) + 1) / 2;
      final breathe = 1 + pulse * 0.05 * (isHover ? 1.4 : 1);
      final r = n.r * breathe;
      // outer glow
      canvas.drawCircle(
          Offset(n.x, n.y),
          r + 10,
          Paint()
            ..color = n.color.withValues(alpha: isHover ? 0.16 : 0.07)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
      // core
      final core = Paint()..color = n.color;
      canvas.drawCircle(Offset(n.x, n.y), r, core);
      // inner highlight
      canvas.drawCircle(Offset(n.x - r * 0.25, n.y - r * 0.25), r * 0.28,
          Paint()..color = Colors.white.withValues(alpha: 0.18));
      // border
      canvas.drawCircle(
          Offset(n.x, n.y),
          r,
          Paint()
            ..color = Colors.white.withValues(alpha: isHover ? 0.9 : 0.0)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4);
      if (n.isHand) {
        // handwritten ring
        canvas.drawCircle(
            Offset(n.x, n.y),
            r + 3,
            Paint()
              ..color = const Color(0xFFE8B84A).withValues(alpha: 0.5)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.0);
      }
      // label with pill
      final label = n.title.split(' ').take(2).join(' ').take(18);
      final tp = TextPainter(
        text: TextSpan(
            text: label,
            style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.92))),
        textDirection: TextDirection.ltr,
      )..layout();
      final pillW = tp.width + 10;
      final pillH = tp.height + 6;
      final pillRect = RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset(n.x, n.y + r + 10), width: pillW, height: pillH),
          const Radius.circular(8));
      canvas.drawRRect(pillRect,
          Paint()..color = const Color(0xFF1E1D26).withValues(alpha: 0.92));
      canvas.drawRRect(
          pillRect,
          Paint()
            ..color = const Color(0xFF2A2835)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8);
      tp.paint(
          canvas, Offset(n.x - tp.width / 2, n.y + r + 10 - tp.height / 2));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GraphPainter old) =>
      old.t != t ||
      old.hovered != hovered ||
      old.pan != pan ||
      old.scale != scale;
}

extension _Take on String {
  String take(int n) => length <= n ? this : '${substring(0, n)}…';
}
