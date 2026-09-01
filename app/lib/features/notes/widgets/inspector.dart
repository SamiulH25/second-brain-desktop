import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/vault/vault.dart';

/// Extracted inspector panel — bucket 2 monolith split.
/// Previously inline in `notes_page.dart:1200+`, now isolated for desktop rail+inspector.
class InspectorPane extends StatelessWidget {
  final VaultNote? note;
  final List<AssetFile> assets;
  final List<AssetFile> orphans;
  final Map<String, String> ocrTextCache;
  final VoidCallback onClose;
  const InspectorPane({super.key, required this.note, required this.assets, required this.orphans, required this.ocrTextCache, required this.onClose});

  @override
  Widget build(BuildContext context) {
    if (note == null) {
      return Container(
        width: 280,
        decoration: BoxDecoration(color: const Color(0xFF14131A), border: Border(left: BorderSide(color: const Color(0xFF2A2835)))),
        child: Center(child: Text('No note', style: GoogleFonts.inter(color: Colors.grey[600]))),
      );
    }
    final backlinks = assets.where((a) => note!.raw.contains(a.relPath)).toList();
    return Container(
      width: 280,
      decoration: BoxDecoration(color: const Color(0xFF14131A), border: Border(left: BorderSide(color: const Color(0xFF2A2835)))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 8),
          child: Row(children: [
            Text('Inspector', style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: Colors.white, fontSize: 12)),
            const Spacer(),
            IconButton(icon: const Icon(Icons.close, size: 16, color: Colors.grey), onPressed: onClose),
          ]),
        ),
        const Divider(height: 1, color: Color(0xFF2A2835)),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(note!.title, style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: note!.tags.map((t) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: const Color(0xFF1E1D26), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF2A2835))), child: Text('#$t', style: GoogleFonts.jetBrainsMono(fontSize: 11, color: Colors.grey[400])))).toList()),
            const SizedBox(height: 12),
            Text('Connections', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.grey[500], letterSpacing: 0.5)),
            const SizedBox(height: 6),
            if (note!.links.isEmpty) Text('No outgoing wikilinks', style: GoogleFonts.inter(fontSize: 11, color: Colors.grey[600])) else ...note!.links.map((l) => Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('[[ $l ]]', style: GoogleFonts.jetBrainsMono(fontSize: 11, color: const Color(0xFF8B7FF5))))),
            const SizedBox(height: 8),
            if (backlinks.isNotEmpty) ...[
              Text('Files', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.grey[500])),
              const SizedBox(height: 4),
              ...backlinks.take(3).map((a) => Text(a.name, style: GoogleFonts.jetBrainsMono(fontSize: 10, color: Colors.grey[500]), overflow: TextOverflow.ellipsis)),
            ],
            const SizedBox(height: 8),
            if (note!.assetRefs.isNotEmpty) ...[
              Text('Assets', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.grey[500])),
              const SizedBox(height: 4),
              ...note!.assetRefs.take(3).map((r) => Text(r, style: GoogleFonts.jetBrainsMono(fontSize: 10, color: Colors.grey[600]), overflow: TextOverflow.ellipsis)),
            ],
          ]),
        ),
      ]),
    );
  }
}
