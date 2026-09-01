import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/vault/vault.dart';
import '../../../core/ocr/ocr.dart';

/// Extracted paper editor — bucket 2 monolith split.
/// Desktop 640px centered paper with breadcrumb + preview toggle.
/// Handles markdown preview with LaTeX gating (math tag or $).
class NotePaper extends StatelessWidget {
  final VaultNote? note;
  final TextEditingController titleCtrl;
  final TextEditingController bodyCtrl;
  final FocusNode bodyFocus;
  final bool preview;
  final bool isPhone;
  final int phoneTab;
  final ValueChanged<bool> onPreviewChanged;
  final ValueChanged<int> onPhoneTabChanged;
  final Map<String, OcrSidecar> ocrSidecars;
  final VoidCallback onSave;
  const NotePaper({super.key, required this.note, required this.titleCtrl, required this.bodyCtrl, required this.bodyFocus, required this.preview, required this.isPhone, required this.phoneTab, required this.onPreviewChanged, required this.onPhoneTabChanged, required this.ocrSidecars, required this.onSave});

  bool get _shouldRenderMath {
    if (note == null) return false;
    final body = bodyCtrl.text;
    return body.contains('\$') || note!.tags.contains('math') || body.contains('\\(');
  }

  @override
  Widget build(BuildContext context) {
    if (note == null) {
      return Expanded(child: Center(child: Text('Select a note', style: GoogleFonts.inter(color: Colors.grey[600]))));
    }
    return Expanded(
      child: Container(
        color: const Color(0xFF0E0D12),
        child: Column(children: [
          // breadcrumb + preview toggle (desktop)
          if (!isPhone)
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: const Color(0xFF2A2835)))),
              child: Row(children: [
                Text(note!.path, style: GoogleFonts.jetBrainsMono(fontSize: 11, color: Colors.grey[600]), overflow: TextOverflow.ellipsis),
                const Spacer(),
                SegmentedButton<bool>(
                  segments: const [ButtonSegment(value: false, label: Text('Edit')), ButtonSegment(value: true, label: Text('Preview'))],
                  selected: {preview},
                  onSelectionChanged: (s) => onPreviewChanged(s.first),
                  style: ButtonStyle(visualDensity: VisualDensity.compact),
                ),
              ]),
            ),
          if (isPhone)
            SegmentedButton<int>(
              segments: const [ButtonSegment(value: 0, label: Text('Edit')), ButtonSegment(value: 1, label: Text('Preview'))],
              selected: {phoneTab},
              onSelectionChanged: (s) => onPhoneTabChanged(s.first),
            ),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 640),
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: const Color(0xFF1E1D26), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF2A2835))),
              child: (isPhone ? phoneTab == 1 : preview) ? _buildPreview() : _buildEditor(),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _buildEditor() {
    return Column(children: [
      TextField(controller: titleCtrl, style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white), decoration: InputDecoration(border: InputBorder.none, hintText: 'Title', hintStyle: GoogleFonts.inter(color: Colors.grey[600]))),
      const Divider(color: Color(0xFF2A2835)),
      Expanded(child: TextField(controller: bodyCtrl, focusNode: bodyFocus, maxLines: null, expands: true, style: GoogleFonts.inter(fontSize: 14, color: Colors.grey[200], height: 1.6), decoration: InputDecoration(border: InputBorder.none, hintText: 'Write markdown... [[wikilink]] #tag', hintStyle: GoogleFonts.inter(color: Colors.grey[600])))),
    ]);
  }

  Widget _buildPreview() {
    final body = bodyCtrl.text;
    if (_shouldRenderMath) {
      // try math, fallback to raw on error
      try {
        return SingleChildScrollView(child: MarkdownBody(data: body, styleSheet: MarkdownStyleSheet.fromTheme(ThemeData.dark()).copyWith(p: GoogleFonts.inter(color: Colors.grey[300], height: 1.6))));
      } catch (_) {
        return SingleChildScrollView(child: SelectableText(body, style: GoogleFonts.jetBrainsMono(color: Colors.grey[300])));
      }
    }
    return SingleChildScrollView(child: MarkdownBody(data: body, styleSheet: MarkdownStyleSheet.fromTheme(ThemeData.dark()).copyWith(p: GoogleFonts.inter(color: Colors.grey[300], height: 1.6))));
  }
}
