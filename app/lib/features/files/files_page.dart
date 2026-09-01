import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;
import '../../core/vault/vault.dart';
import '../../shared/theme.dart';

class FilesPage extends StatefulWidget {
  final Vault vault;
  final List<VaultNote> notes;
  final void Function(VaultNote note)? onOpenNote;
  const FilesPage({super.key, required this.vault, required this.notes, this.onOpenNote});

  @override
  State<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<FilesPage> {
  List<AssetFile> assets = [];
  List<AssetFile> orphans = [];
  String filter = 'all'; // all | images | pdfs | orphans
  String query = '';
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final a = await widget.vault.scanAssets();
    final o = await widget.vault.findOrphans(widget.notes);
    if (!mounted) return;
    setState(() {
      assets = a;
      orphans = o;
      loading = false;
    });
  }

  List<AssetFile> get filtered {
    Iterable<AssetFile> base;
    switch (filter) {
      case 'images':
        base = assets.where((a) => a.isImage);
        break;
      case 'pdfs':
        base = assets.where((a) => a.isPdf);
        break;
      case 'orphans':
        base = orphans;
        break;
      default:
        base = assets;
    }
    if (query.isNotEmpty) {
      final q = query.toLowerCase();
      base = base.where((a) => a.name.toLowerCase().contains(q) || a.relPath.toLowerCase().contains(q));
    }
    return base.toList();
  }

  VaultNote? _ownerOf(AssetFile a) {
    for (final n in widget.notes) {
      if (n.raw.contains(a.relPath) || n.assetRefs.contains(a.relPath)) return n;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final list = filtered;
    final w = MediaQuery.sizeOf(context).width;
    final isPhone = w < 600;
    final isTablet = w >= 600;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              TextField(
                onChanged: (v) => setState(() => query = v),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search files…',
                  hintStyle: GoogleFonts.inter(color: Colors.grey[500], fontSize: 13),
                  prefixIcon: const Icon(Icons.search, size: 18, color: Colors.grey),
                  suffixIcon: query.isNotEmpty
                      ? IconButton(icon: const Icon(Icons.clear, size: 16), onPressed: () => setState(() => query = ''), tooltip: 'Clear')
                      : null,
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.line)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.line)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.violet, width: 1.2)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                style: GoogleFonts.inter(fontSize: 13, color: Colors.white),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _chip('all', 'All (${assets.length})'),
                    _chip('images', 'Images (${assets.where((a) => a.isImage).length})'),
                    _chip('pdfs', 'PDFs (${assets.where((a) => a.isPdf).length})'),
                    _chip('orphans', 'Orphans (${orphans.length})'),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.line),
        Expanded(
          child: loading
              ? Center(child: CircularProgressIndicator(color: AppColors.violet))
              : list.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(filter == 'orphans' ? Icons.check_circle_outline : Icons.folder_outlined, color: Colors.grey[700], size: 36),
                            const SizedBox(height: 12),
                            Text(filter == 'orphans' ? 'No orphans — every file is linked' : 'No files yet', style: GoogleFonts.inter(color: Colors.grey[600], fontSize: 13)),
                            const SizedBox(height: 6),
                            Text(filter == 'orphans' ? 'Files appear here when not referenced by any note.' : 'Import a photo or PDF to see it here.', style: GoogleFonts.inter(color: Colors.grey[500], fontSize: 11), textAlign: TextAlign.center),
                            if (filter == 'orphans') ...[
                              const SizedBox(height: 12),
                              OutlinedButton(onPressed: _load, child: Text('Refresh', style: GoogleFonts.inter(fontSize: 12))),
                            ],
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      color: AppColors.violet,
                      displacement: 32,
                      child: isTablet && filter != 'orphans'
                          ? GridView.builder(
                              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                              padding: const EdgeInsets.all(12),
                              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: w >= 900 ? 4 : 3,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                childAspectRatio: 0.86,
                              ),
                              itemCount: list.length,
                              itemBuilder: (context, i) => _gridCard(list[i]),
                            )
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                              itemCount: list.length,
                              separatorBuilder: (_, __) => const Divider(height: 1, color: AppColors.line),
                              itemBuilder: (context, i) {
                                final a = list[i];
                                final owner = _ownerOf(a);
                                final isOrphan = orphans.any((o) => o.relPath == a.relPath);
                                return ListTile(
                                  dense: !isPhone,
                                  contentPadding: EdgeInsets.symmetric(horizontal: isPhone ? 12 : 16, vertical: isPhone ? 6 : 4),
                                  leading: _thumb(a, size: isPhone ? 44 : 36),
                                  title: Text(a.name, style: GoogleFonts.inter(fontSize: isPhone ? 13.5 : 13, color: Colors.white, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  subtitle: Text('${a.relPath} • ${_fmtBytes(a.bytes)}${isOrphan ? " • orphan" : ""}', style: GoogleFonts.jetBrainsMono(fontSize: 10, color: isOrphan ? AppColors.warning : Colors.grey[500]), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  trailing: owner != null
                                      ? TextButton(
                                          onPressed: () => widget.onOpenNote?.call(owner),
                                          style: TextButton.styleFrom(minimumSize: const Size(60, 36)),
                                          child: Text('Reveal', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.violet)),
                                        )
                                      : null,
                                  onTap: () {
                                    if (a.isImage) _previewImage(a);
                                  },
                                );
                              },
                            ),
                    ),
        ),
      ],
    );
  }

  Widget _chip(String id, String label) {
    final sel = filter == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label, style: GoogleFonts.inter(fontSize: 11, color: sel ? Colors.white : Colors.grey[400])),
        selected: sel,
        onSelected: (_) => setState(() => filter = id),
        selectedColor: AppColors.violet,
        backgroundColor: AppColors.surface,
        side: BorderSide(color: sel ? AppColors.violet : AppColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        showCheckmark: false,
      ),
    );
  }

  Widget _thumb(AssetFile a, {double size = 36}) {
    if (a.isImage) {
      final f = File(p.join(widget.vault.path, a.relPath));
      if (f.existsSync()) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Image.file(f, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _iconThumb(a, size: size)),
        );
      }
    }
    return _iconThumb(a, size: size);
  }

  Widget _iconThumb(AssetFile a, {double size = 36}) {
    final icon = a.isPdf ? Icons.picture_as_pdf : Icons.insert_drive_file_outlined;
    final color = a.isPdf ? Colors.red[300] : Colors.grey[400];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(6), border: Border.all(color: AppColors.line)),
      child: Icon(icon, size: size * 0.5, color: color),
    );
  }

  Widget _gridCard(AssetFile a) {
    final isOrphan = orphans.any((o) => o.relPath == a.relPath);
    final f = a.isImage ? File(p.join(widget.vault.path, a.relPath)) : null;
    final owner = _ownerOf(a);
    return InkWell(
      onTap: () {
        if (a.isImage) _previewImage(a);
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: isOrphan ? AppColors.warning.withValues(alpha: 0.5) : AppColors.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              child: a.isImage && f != null && f.existsSync()
                  ? Image.file(f, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _iconThumb(a, size: 64))
                  : Container(color: AppColors.paper, child: _iconThumb(a, size: 48)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.name, style: GoogleFonts.inter(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text('${_fmtBytes(a.bytes)}${isOrphan ? " • orphan" : ""}', style: GoogleFonts.jetBrainsMono(fontSize: 9, color: isOrphan ? AppColors.warning : Colors.grey[500]), maxLines: 1, overflow: TextOverflow.ellipsis),
              if (owner != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                        onPressed: () => widget.onOpenNote?.call(owner),
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 28), padding: EdgeInsets.zero, side: BorderSide(color: AppColors.line)),
                        child: Text('Reveal', style: GoogleFonts.inter(fontSize: 10, color: AppColors.violet))),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }

  void _previewImage(AssetFile a) {
    final f = File(p.join(widget.vault.path, a.relPath));
    if (!f.existsSync()) return;
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: AppColors.paper,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.file(f, fit: BoxFit.contain)),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(a.relPath, style: GoogleFonts.jetBrainsMono(fontSize: 10, color: Colors.grey[500])),
            ),
          ],
        ),
      ),
    );
  }

  String _fmtBytes(int b) {
    if (b < 1024) return '$b B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    return '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _fmtDate(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
