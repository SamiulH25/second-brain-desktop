import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

import '../../core/config/vault_config.dart';
import '../../core/db/app_db.dart';
import '../../core/db/vault_indexer.dart';
import '../../core/vault/git.dart';
import '../../core/vault/vault.dart';
import '../../core/ocr/ocr.dart';
import '../../core/ocr/ocr_queue.dart';
import '../../core/sync/sync_service.dart';
import '../../shared/theme.dart';
import '../../shared/responsive.dart';
import '../graph/graph_page.dart';
import '../ink/handwritten_note_page.dart';
import '../sync/pairing_page.dart';
import 'widgets/grouped_list.dart';
import 'widgets/inspector.dart';
import 'widgets/note_paper.dart';
enum AppTab { notes, map, files }

class NotesPage extends ConsumerStatefulWidget {
  final Vault vault;
  final void Function(String mode)? onThemeChanged;
  final String? themeModeStr;
  const NotesPage(
      {super.key, required this.vault, this.onThemeChanged, this.themeModeStr});
  @override
  ConsumerState<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends ConsumerState<NotesPage> {
  List<VaultNote> notes = [];
  VaultNote? active;
  String query = '';
  bool preview = false;
  // phone-only: 0 = Edit, 1 = Preview
  int phoneEditorTab = 0;
  String activeFilter = 'all';
  bool syncEnabled = false;
  List<AssetFile> assets = [];
  List<AssetFile> orphans = [];
  StreamSubscription? watchSub;
  OverlayEntry? autocompleteOverlay;
  final searchCtrl = TextEditingController();
  final searchFocus = FocusNode();
  final titleCtrl = TextEditingController();
  final bodyCtrl = TextEditingController();
  final bodyFocus = FocusNode();
  OcrService? ocrService;
  OcrQueue? ocrQueue;
  SyncService? syncService;
  String? syncStatus;
  Map<String, String> ocrTextCache = {};
  Map<String, OcrSidecar> ocrSidecarCache = {};
  bool searchFocused = false;
  bool isDirty = false;
  bool isSaving = false;
  Timer? autosaveTimer;
  double sidebarWidth = 300;
  // Drift + Git wiring (bucket 1)
  AppDb? appDb;
  VaultIndexer? indexer;
  VaultGit? vaultGit;
  Timer? _ftsDebounce;
  List<VaultNote>? _ftsResults; // null = no FTS filter, else filtered list
  int selectedAutocompleteIndex = 0;
  List<VaultNote> wikiCandidates = [];
  List<String> tagCandidates = [];
  int autocompleteStart = 0;
  bool autocompleteIsWiki = true;
  final LayerLink _autocompleteLink = LayerLink();
  bool _isLoading = true;
  String? _loadError;
  bool inspectorOpen = true;
  bool railVisible = true;
  bool listVisible = true;
  AppTab selectedTab = AppTab.notes;
  @override
  void initState() {
    super.initState();
    _loadSidebarWidth();
    _load();
    _loadAssets();
    _initWatcher();
    _initOcr();
    _initSync();
    _initDbAndGit();
    titleCtrl.addListener(_onDirty);
    bodyCtrl.addListener(_onBodyChangedCombined);
    searchFocus.addListener(
        () => setState(() => searchFocused = searchFocus.hasFocus));
    bodyFocus.addListener(() {
      if (!bodyFocus.hasFocus) _hideAutocomplete();
    });
    searchCtrl.addListener(_onQueryChanged);
  }

  Future<void> _initDbAndGit() async {
    try {
      appDb = AppDb();
      indexer = VaultIndexer(db: appDb!, vault: widget.vault);
      // initial sync with OCR cache (may be empty initially)
      await indexer!.syncFromVault(ocrByPath: ocrTextCache);
      await indexer!.startWatching(ocrByPath: () => ocrTextCache);
    } catch (_) {}
    try {
      vaultGit = VaultGit(widget.vault.path);
      await vaultGit!.ensureInit();
      final enabled = await VaultConfig.getGitAutoCommit();
      if (!enabled) vaultGit = null;
    } catch (_) {}
  }

  void _onQueryChanged() {
    final q = searchCtrl.text;
    query = q;
    _ftsDebounce?.cancel();
    if (q.trim().isEmpty) {
      setState(() => _ftsResults = null);
      return;
    }
    _ftsDebounce = Timer(const Duration(milliseconds: 220), () async {
      if (appDb == null) return;
      try {
        final res = await appDb!.searchFts(q);
        // map FTS Note (drift) paths back to VaultNote via current notes
        final pathSet = res.map((e) => e.path).toSet();
        final mapped = notes.where((n) => pathSet.contains(n.path)).toList();
        // preserve FTS rank order
        final rank = {for (int i = 0; i < res.length; i++) res[i].path: i};
        mapped.sort((a, b) => (rank[a.path] ?? 999).compareTo(rank[b.path] ?? 999));
        // fallback to linear if FTS returned empty but linear would match (e.g., substring)
        List<VaultNote> finalList = mapped;
        if (mapped.isEmpty) {
          final lower = q.toLowerCase();
          finalList = notes.where((n) {
            final ocrForNote = n.assetRefs.map((r) => ocrTextCache[r] ?? '').join(' ');
            final hay = (n.title + n.body + n.tags.join(' ') + ' $ocrForNote').toLowerCase();
            return hay.contains(lower);
          }).toList();
        }
        if (mounted) setState(() => _ftsResults = finalList);
      } catch (_) {
        if (mounted) setState(() => _ftsResults = null);
      }
    });
  }

  Future<void> _loadSidebarWidth() async {
    sidebarWidth = await VaultConfig.getSidebarWidth();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    autosaveTimer?.cancel();
    _ftsDebounce?.cancel();
    watchSub?.cancel();
    autocompleteOverlay?.remove();
    indexer?.stop();
    vaultGit?.dispose();
    searchCtrl.removeListener(_onQueryChanged);
    searchCtrl.dispose();
    searchFocus.dispose();
    titleCtrl.dispose();
    bodyCtrl.dispose();
    bodyFocus.dispose();
    super.dispose();
  }

  void _onDirty() {
    if (active == null) return;
    final dirty =
        titleCtrl.text != active!.title || bodyCtrl.text != active!.body;
    if (dirty != isDirty) setState(() => isDirty = dirty);
    if (dirty) _scheduleAutosave();
  }

  void _onBodyChangedCombined() {
    _onDirty();
    _onBodyChanged();
  }

  void _scheduleAutosave() {
    autosaveTimer?.cancel();
    if (!isDirty) return;
    autosaveTimer = Timer(const Duration(milliseconds: 1400), () {
      if (isDirty && !isSaving) _save(silent: true);
    });
  }

  Future<void> _initOcr() async {
    ocrService = await createOcr();
    ocrQueue = OcrQueue(vault: widget.vault, ocr: ocrService!);
    ocrQueue!.onQueueDrained = () async {
      await _refreshOcrCache();
      if (mounted) setState(() {});
    };
    await ocrQueue!.recoverPending();
    await _refreshOcrCache();
    if (mounted) setState(() {});
  }
  Future<void> _initSync() async {
    try {
      // Reuse appDb if already created in _initDbAndGit to avoid two DB instances
      final db = appDb ?? AppDb();
      appDb ??= db;
      syncService = SyncService(vault: widget.vault, db: db);
      final paired = await syncService!.isPaired();
      if (mounted) setState(() => syncEnabled = paired);
      if (paired) {
        syncStatus = 'Paired';
        // start polling + WS (bucket 3)
        // ignore: unawaited_futures
        syncService!.startPolling().catchError((_) {});
      } else {
        syncStatus = 'Offline — sync off';
      }
    } catch (_) {
      syncStatus = 'Offline';
    }
    if (mounted) setState(() {});
  }

  void _openPairing() async {
    if (syncService == null) {
      final db = appDb ?? AppDb();
      appDb ??= db;
      syncService = SyncService(vault: widget.vault, db: db);
    }
    await Navigator.push(context, MaterialPageRoute(builder: (_) => PairingPage(sync: syncService!)));
    final paired = await syncService!.isPaired();
    if (paired) {
      // ignore: unawaited_futures
      syncService!.startPolling().catchError((_) {});
    } else {
      await syncService!.disconnect();
    }
    if (mounted) setState(() {
      syncEnabled = paired;
      syncStatus = paired ? 'Paired' : 'Offline — sync off';
    });
  }


  Future<void> _refreshOcrCache() async {
    final cache = <String, String>{};
    final sidecars = <String, OcrSidecar>{};
    for (final n in notes) {
      if (!n.isHandwritten) continue;
      final scs = await widget.vault.readOcrSidecarsForNote(n);
      for (final e in scs.entries) {
        cache[e.key] = e.value.text;
        sidecars[e.key] = e.value;
      }
    }
    ocrTextCache = cache;
    ocrSidecarCache = sidecars;
  }


  Future<void> _initWatcher() async {
    watchSub = widget.vault.watchNotes().listen((scanned) async {
      if (!mounted) return;
      setState(() {
        notes = scanned;
        _isLoading = false;
      });
      await _refreshOcrCache();
      if (!mounted) return;
      if (active != null) {
        final updated = scanned.where((n) => n.id == active!.id).toList();
        if (updated.isNotEmpty && updated.first.raw != active!.raw) {
          if (!isDirty && !bodyFocus.hasFocus) {
            active = updated.first;
            titleCtrl.text = active!.title;
            bodyCtrl.text = active!.body;
            isDirty = false;
          } else {
            active = updated.first;
          }
          _updateWindowTitle();
        }
      }
      _loadAssets();
      if (mounted) setState(() {});
    }, onError: (e) {
      if (mounted) setState(() => _loadError = e.toString());
    });
  }

  Future<void> _load() async {
    try {
      final scanned = await widget.vault.scan();
      setState(() {
        notes = scanned;
        _isLoading = false;
        _loadError = null;
        if (active == null && scanned.isNotEmpty) {
          final preferred = scanned.where((n) => n.id == '01J8XK7M').toList();
          active = preferred.isNotEmpty ? preferred.first : scanned.first;
          titleCtrl.text = active!.title;
          bodyCtrl.text = active!.body;
          isDirty = false;
          _updateWindowTitle();
        } else if (active != null) {
          final updated = scanned.where((n) => n.id == active!.id).toList();
          if (updated.isNotEmpty && !isDirty) {
            active = updated.first;
            _updateWindowTitle();
          }
        }
      });
      await _refreshOcrCache();
      _loadAssets();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted)
        setState(() {
          _isLoading = false;
          _loadError = e.toString();
        });
    }
  }

  void _updateWindowTitle() {
    if (active == null) return;
    try {
      windowManager.setTitle('${active!.title} — Second Brain');
    } catch (_) {}
  }

  Future<void> _loadAssets() async {
    try {
      final a = await widget.vault.scanAssets();
      final o = await widget.vault.findOrphans(notes);
      if (!mounted) return;
      setState(() {
        assets = a;
        orphans = o;
      });
    } catch (_) {}
  }

  List<VaultNote> get filtered {
    // FTS path: when query active and FTS has results, use ranked FTS; else linear fallback
    Iterable<VaultNote> base;
    if (query.isNotEmpty && _ftsResults != null) {
      base = _ftsResults!;
    } else if (query.isNotEmpty) {
      final q = query.toLowerCase();
      base = notes.where((n) {
        final ocrForNote = n.assetRefs.map((r) => ocrTextCache[r] ?? ocrSidecarCache[r]?.text ?? '').join(' ');
        final hay = (n.title + n.body + n.tags.join(' ') + (n.frontmatter['source']?.toString() ?? '') + ' $ocrForNote').toLowerCase();
        return hay.contains(q);
      });
    } else {
      base = notes;
    }
    if (activeFilter == 'handwritten') {
      base = base.where((n) => n.isHandwritten);
    } else if (activeFilter == 'physics') {
      base = base.where((n) =>
          n.tags.contains('physics') ||
          n.tags.contains('kinematics') ||
          n.path.contains('physics'));
    }
    return base.toList();
  }

  void _open(VaultNote n) async {
    if (isDirty) {
      await _save(silent: true);
    }
    setState(() {
      active = n;
      titleCtrl.text = n.title;
      bodyCtrl.text = n.body;
      preview = false;
      isDirty = false;
    });
    _hideAutocomplete();
    _updateWindowTitle();
  }

  Future<void> _save({bool silent = false}) async {
    if (active == null) return;
    if (!isDirty && silent) return;
    setState(() => isSaving = true);
    try {
      await widget.vault.updateNote(active!,
          newTitle: titleCtrl.text, newBody: bodyCtrl.text);
      // git + indexer + sync hooks (bucket 1+3)
      try {
        vaultGit?.scheduleCommit('update ${active!.path}');
        // update indexer with latest OCR cache
        indexer?.syncFromVault(ocrByPath: ocrTextCache);
        // opportunistic push if paired
        if (syncService != null && await syncService!.isPaired()) {
          // ignore: unawaited_futures
          syncService!.push().catchError((_) {});
        }
      } catch (_) {}
      await _load();
      if (mounted) {
        setState(() {
          isDirty = false;
          isSaving = false;
        });
        if (!silent) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Saved — ${active!.title}',
                style: GoogleFonts.inter(fontSize: 12)),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF1E1D26),
            duration: const Duration(milliseconds: 1100),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: Color(0xFF2A2835))),
          ));
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Save failed: $e'),
            backgroundColor: Colors.red.shade900));
      }
    }
  }

  Future<void> _createTyped() async {
    if (isDirty) await _save(silent: true);
    final title =
        'Untitled ${DateTime.now().toIso8601String().substring(0, 10)}';
    String? rel;
    try {
      rel = await widget.vault
          .createNote(title: title, body: '# $title\n\n', tags: []);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to create note: $e — vault: ${widget.vault.path}',
              style: GoogleFonts.inter(color: Colors.white, fontSize: 12)),
          backgroundColor: Colors.red.shade900,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ));
      }
      return;
    }
    try {
      vaultGit?.scheduleCommit('create $rel');
      indexer?.syncFromVault(ocrByPath: ocrTextCache);
      if (syncService != null && await syncService!.isPaired()) {
        // ignore: unawaited_futures
        syncService!.push().catchError((_) {});
      }
    } catch (_) {}
    await _load();
    final created = notes.where((n) => n.path == rel).toList();
    if (created.isNotEmpty) {
      HapticFeedback.mediumImpact();
      _open(created.first);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Note created but not visible — check vault scan: $rel',
            style: GoogleFonts.inter(color: Colors.white, fontSize: 12)),
        backgroundColor: const Color(0xFF1E1D26),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _deleteActive() async {
    if (active == null) return;
    final confirm = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              backgroundColor: const Color(0xFF1E1D26),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Color(0xFF2A2835))),
              title: Text('Delete note?',
                  style: GoogleFonts.inter(color: Colors.white)),
              content: Text(
                  'Delete ${active!.title}? This moves the file to trash (deletes .md).',
                  style:
                      GoogleFonts.inter(color: Colors.grey[400], fontSize: 13)),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: Text('Cancel',
                        style: GoogleFonts.inter(color: Colors.grey[400]))),
                FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: Colors.red.shade700),
                    onPressed: () => Navigator.pop(c, true),
                    child: Text('Delete',
                        style: GoogleFonts.inter(color: Colors.white)))
              ],
            ));
    if (confirm != true) return;
    await widget.vault.deleteNote(active!.path);
    setState(() {
      active = null;
      isDirty = false;
    });
    await _load();
  }

  Future<void> _pickPhoto() async {
    final res = await FilePicker.platform.pickFiles(
        type: FileType.image, allowMultiple: true, withData: false);
    if (res == null || res.files.isEmpty) return;
    final srcPaths = res.files.where((f) => f.path != null).map((f) => f.path!).toList();
    if (srcPaths.isEmpty) return;
    // Copy all selected images into vault
    final relAssets = <String>[];
    for (final src in srcPaths) {
      final rel = await widget.vault.copyAsset(src);
      relAssets.add(rel);
    }
    final title = 'Handwritten ${DateTime.now().toIso8601String().substring(0, 10)}';
    final embeds = relAssets.map((r) => '![[ $r ]]').join('\n\n');
    final body = '# $title\n\n$embeds\n\n> OCR pending — image preserved, searchable after transcription.\n';
    final relNote = await widget.vault.createNote(title: title, body: body, tags: [
      'handwritten'
    ], source: {
      'type': 'handwritten',
      'assetRefs': relAssets,
      'ocrStatus': OcrStatus.pending,
    });
    // Create pending sidecars immediately
    for (final rel in relAssets) {
      final sc = OcrSidecar(
        assetRel: rel,
        model: 'none',
        confidence: 0,
        text: '',
        status: OcrStatus.pending,
        created: DateTime.now().toUtc().toIso8601String(),
      );
      await widget.vault.writeOcrSidecar(sc);
    }
    await _load();
    final created = notes.where((n) => n.path == relNote).toList();
    if (created.isNotEmpty) _open(created.first);
    // Enqueue each asset for background OCR
    for (final rel in relAssets) {
      ocrQueue?.enqueue(rel, relNote);
    }
    if (mounted) {
      try {
        Navigator.pop(context);
      } catch (_) {}
    }
  }

  Future<void> _pickPdf() async {
    final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false);
    if (res == null || res.files.single.path == null) return;
    final src = res.files.single.path!;
    final relAsset = await widget.vault.copyAsset(src);
    final title = p.basenameWithoutExtension(src);
    final body =
        '# $title\n\n![[ $relAsset ]]\n\n*PDF imported ${DateTime.now().toIso8601String().substring(0, 10)}*\n';
    final relNote =
        await widget.vault.createNote(title: title, body: body, tags: [
      'pdf'
    ], source: {
      'type': 'import',
      'assetRefs': [relAsset]
    });
    await _load();
    final created = notes.where((n) => n.path == relNote).toList();
    if (created.isNotEmpty) _open(created.first);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _createHandwritten() async {
    final res = await Navigator.push<VaultNote?>(
      context,
      MaterialPageRoute(builder: (_) => HandwrittenNotePage(vault: widget.vault, ocrService: ocrService, ocrQueue: ocrQueue)),
    );
    await _load();
    await _loadAssets();
    if (res != null) {
      final found = notes.where((n) => n.id == res.id).toList();
      if (found.isNotEmpty) _open(found.first);
    } else if (mounted) {
      try {
        Navigator.pop(context);
      } catch (_) {}
    }
    await _refreshOcrCache();
  }

  void _onBodyChanged() {
    final text = bodyCtrl.text;
    final sel = bodyCtrl.selection;
    if (!sel.isValid || sel.baseOffset < 0 || !bodyFocus.hasFocus) {
      _hideAutocomplete();
      return;
    }
    final before = text.substring(0, sel.baseOffset);
    final wikim = RegExp(r'\[\[([^\]\n]*)$').firstMatch(before);
    final tagm = RegExp(r'#([\w-]*)$').firstMatch(before);
    if (wikim != null) {
      final q = wikim.group(1)!.toLowerCase();
      final candidates = notes
          .where((n) =>
              n.title.toLowerCase().contains(q) ||
              n.id.toLowerCase().contains(q))
          .take(6)
          .toList();
      if (candidates.isNotEmpty) {
        wikiCandidates = candidates;
        tagCandidates = [];
        autocompleteIsWiki = true;
        autocompleteStart = sel.baseOffset - q.length - 2;
        selectedAutocompleteIndex = 0;
        _showAutocomplete();
        return;
      }
    }
    if (tagm != null) {
      final q = tagm.group(1)!.toLowerCase();
      final allTags = notes
          .expand((n) => n.tags)
          .toSet()
          .where((t) => t.toLowerCase().contains(q))
          .take(6)
          .toList();
      if (allTags.isNotEmpty) {
        tagCandidates = allTags;
        wikiCandidates = [];
        autocompleteIsWiki = false;
        autocompleteStart = sel.baseOffset - q.length - 1;
        selectedAutocompleteIndex = 0;
        _showAutocomplete();
        return;
      }
    }
    _hideAutocomplete();
  }

  void _showAutocomplete() {
    _hideAutocomplete();
    final overlay = Overlay.of(context);
    autocompleteOverlay = OverlayEntry(builder: (c) {
      final isWiki = autocompleteIsWiki;
      final items = isWiki ? wikiCandidates : tagCandidates;
      return CompositedTransformFollower(
        link: _autocompleteLink,
        showWhenUnlinked: false,
        offset: const Offset(0, 8),
        child: Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 16,
            borderRadius: BorderRadius.circular(12),
            color: const Color(0xFF1E1D26),
            shadowColor: Colors.black.withValues(alpha: 0.5),
            child: Container(
              width: isWiki ? 340 : 240,
              constraints: const BoxConstraints(maxHeight: 280),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF2A2835))),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                    child: Row(children: [
                      Icon(isWiki ? Icons.link : Icons.tag,
                          size: 12, color: Colors.grey[500]),
                      const SizedBox(width: 6),
                      Text(
                          isWiki
                              ? 'WIKILINK — ↑↓ ↵ to insert · Esc to dismiss'
                              : 'TAG — ↑↓ ↵ to insert',
                          style: GoogleFonts.jetBrainsMono(
                              fontSize: 10,
                              color: Colors.grey[500],
                              letterSpacing: 0.5)),
                    ]),
                  ),
                  const Divider(height: 1, color: Color(0xFF2A2835)),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final selected = i == selectedAutocompleteIndex;
                        if (isWiki) {
                          final n = wikiCandidates[i];
                          return InkWell(
                            onTap: () => _applyAutocomplete(i),
                            child: Container(
                              color: selected
                                  ? const Color(0xFF8B7FF5)
                                      .withValues(alpha: 0.18)
                                  : Colors.transparent,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              child: Row(children: [
                                Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                        color: selected
                                            ? const Color(0xFF8B7FF5)
                                            : Colors.grey[600],
                                        shape: BoxShape.circle)),
                                const SizedBox(width: 10),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(n.title,
                                          style: GoogleFonts.inter(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: selected
                                                  ? Colors.white
                                                  : Colors.grey[200])),
                                      Text(n.path,
                                          style: GoogleFonts.jetBrainsMono(
                                              fontSize: 10,
                                              color: Colors.grey[500]),
                                          overflow: TextOverflow.ellipsis),
                                    ])),
                                if (selected)
                                  Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                          color: const Color(0xFF8B7FF5),
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                      child: Text('↵',
                                          style: GoogleFonts.inter(
                                              fontSize: 10,
                                              color: Colors.white))),
                              ]),
                            ),
                          );
                        } else {
                          final t = tagCandidates[i];
                          return InkWell(
                            onTap: () => _applyAutocomplete(i),
                            child: Container(
                              color: selected
                                  ? const Color(0xFF8B7FF5)
                                      .withValues(alpha: 0.18)
                                  : Colors.transparent,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 9),
                              child: Row(children: [
                                Text('#$t',
                                    style: GoogleFonts.jetBrainsMono(
                                        fontSize: 12,
                                        color: selected
                                            ? Colors.white
                                            : Colors.grey[300])),
                                const Spacer(),
                                if (selected)
                                  const Icon(Icons.keyboard_return,
                                      size: 14, color: Color(0xFF8B7FF5)),
                              ]),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
    overlay.insert(autocompleteOverlay!);
  }

  void _applyAutocomplete(int index) {
    if (autocompleteOverlay == null) return;
    final isWiki = autocompleteIsWiki;
    final old = bodyCtrl.text;
    final sel = bodyCtrl.selection.baseOffset;
    String insert;
    if (isWiki) {
      if (index < 0 || index >= wikiCandidates.length) return;
      insert = '[[${wikiCandidates[index].title}]]';
    } else {
      if (index < 0 || index >= tagCandidates.length) return;
      insert = '#${tagCandidates[index]} ';
    }
    final newText =
        old.substring(0, autocompleteStart) + insert + old.substring(sel);
    bodyCtrl.text = newText;
    bodyCtrl.selection =
        TextSelection.collapsed(offset: autocompleteStart + insert.length);
    _hideAutocomplete();
    bodyFocus.requestFocus();
  }

  bool _handleAutocompleteKey(KeyEvent event) {
    if (autocompleteOverlay == null) return false;
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
        setState(() {
          final len =
              autocompleteIsWiki ? wikiCandidates.length : tagCandidates.length;
          selectedAutocompleteIndex = (selectedAutocompleteIndex + 1) % len;
        });
        _showAutocomplete();
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
        setState(() {
          final len =
              autocompleteIsWiki ? wikiCandidates.length : tagCandidates.length;
          selectedAutocompleteIndex =
              (selectedAutocompleteIndex - 1 + len) % len;
        });
        _showAutocomplete();
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.enter) {
        _applyAutocomplete(selectedAutocompleteIndex);
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.escape) {
        _hideAutocomplete();
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.tab) {
        _applyAutocomplete(selectedAutocompleteIndex);
        return true;
      }
    }
    return false;
  }

  void _hideAutocomplete() {
    if (autocompleteOverlay != null) {
      try {
        autocompleteOverlay?.remove();
      } catch (_) {}
      autocompleteOverlay = null;
    }
    wikiCandidates = [];
    tagCandidates = [];
  }

  void _openMap() {
    setState(() => selectedTab = AppTab.map);
  }

  void _openFiles() {
    setState(() => selectedTab = AppTab.files);
  }

  void _openFilesSheet() {
    // kept for quick sheet access via long-press; not used as primary tab is _buildFilesTab
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: const BoxDecoration(
            color: Color(0xFF1E1D26),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        child: Column(children: [
          const SizedBox(height: 12),
          Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey[700],
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 12),
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                Text('Files',
                    style: GoogleFonts.inter(
                        fontWeight: FontWeight.w600, color: Colors.white)),
                const SizedBox(width: 8),
                Text('assets/ · ${assets.length} files',
                    style: GoogleFonts.jetBrainsMono(
                        fontSize: 11, color: Colors.grey[500])),
                const Spacer(),
                if (orphans.isNotEmpty)
                  Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                          color: Colors.amber.shade900.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.amber.shade800)),
                      child: Text('${orphans.length} orphans',
                          style: GoogleFonts.inter(
                              fontSize: 11, color: Colors.amber[200])))
              ])),
          const Divider(color: Color(0xFF2A2835)),
          Expanded(
              child: assets.isEmpty
                  ? Center(
                      child: Text('No assets — drag images here',
                          style: GoogleFonts.inter(color: Colors.grey[600])))
                  : ListView.separated(
                      itemCount: assets.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, color: Color(0xFF2A2835)),
                      itemBuilder: (_, i) => _assetRow(assets[i])
                          .animate(delay: (i * 40).ms)
                          .fadeIn(duration: 220.ms)
                          .slideX(begin: 0.04, end: 0))),
        ]),
      ),
    );
  }

  // ignore: unused_element
  void _legacyOpenFilesSheet() => _openFilesSheet();

  Widget _assetRow(AssetFile f) {
    final isOrphan = orphans.any((o) => o.relPath == f.relPath);
    final thumb = f.isImage
        ? ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(File(p.join(widget.vault.path, f.relPath)),
                width: 44,
                height: 44,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                        color: const Color(0xFF252433),
                        borderRadius: BorderRadius.circular(8)),
                    child:
                        const Icon(Icons.image, size: 18, color: Colors.grey))))
        : Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                color: Colors.red.shade900.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(8)),
            child: const Icon(Icons.picture_as_pdf,
                size: 18, color: Colors.redAccent));
    return ListTile(
      leading: thumb,
      title: Row(children: [
        Expanded(
            child: Text(f.name,
                style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.white),
                overflow: TextOverflow.ellipsis)),
        if (isOrphan)
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                  color: Colors.amber.shade700,
                  borderRadius: BorderRadius.circular(10)),
              child: Text('orphan',
                  style: GoogleFonts.inter(fontSize: 10, color: Colors.white))),
        if (f.isImage)
          Container(
              margin: const EdgeInsets.only(left: 6),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                  color: const Color(0xFF252433),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF2A2835))),
              child: Text('image',
                  style: GoogleFonts.jetBrainsMono(
                      fontSize: 10, color: Colors.grey[400]))),
      ]),
      subtitle: Text('${_formatBytes(f.bytes)} · ${f.relPath}',
          style:
              GoogleFonts.jetBrainsMono(fontSize: 11, color: Colors.grey[500]),
          overflow: TextOverflow.ellipsis),
      trailing: OutlinedButton(
          onPressed: () => _revealAsset(f),
          style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFF2A2835)),
              foregroundColor: Colors.white),
          child: Text('Reveal', style: GoogleFonts.inter(fontSize: 12))),
      dense: true,
    );
  }

  String _formatBytes(int b) {
    if (b < 1024) return '$b B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  void _revealAsset(AssetFile f) {
    final linked = notes.where((n) => n.raw.contains(f.relPath)).toList();
    if (linked.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text('${f.name} not linked — orphan', style: GoogleFonts.inter()),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1E1D26)));
      return;
    }
    Navigator.pop(context);
    _open(linked.first);
  }

  Future<void> _pickVaultPath() async {
    final res = await FilePicker.platform
        .getDirectoryPath(dialogTitle: 'Choose Vault Folder');
    if (res == null) return;
    await VaultConfig.setPath(res);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Vault path set to $res — restart to apply',
            style: GoogleFonts.inter(fontSize: 12)),
        backgroundColor: const Color(0xFF1E1D26),
        behavior: SnackBarBehavior.floating));
  }

  void _showSettings() {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1E1D26),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF2A2835))),
        title: Text('Settings',
            style: GoogleFonts.inter(
                fontWeight: FontWeight.w600, color: Colors.white)),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.folder, color: Colors.white70),
                      title: Text('Vault path',
                          style: GoogleFonts.inter(
                              color: Colors.white, fontSize: 13)),
                      subtitle: Text(widget.vault.path,
                          style: GoogleFonts.jetBrainsMono(
                              fontSize: 11, color: Colors.grey[500])),
                      trailing: OutlinedButton(
                          onPressed: _pickVaultPath,
                          style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFF2A2835))),
                          child: Text('Change',
                              style: GoogleFonts.inter(
                                  fontSize: 11, color: Colors.white)))),
                  const Divider(color: Color(0xFF2A2835)),
                  SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Sync (opt-in)',
                          style: GoogleFonts.inter(
                              color: Colors.white, fontSize: 13)),
                      subtitle: Text(
                          syncStatus ?? (syncEnabled ? 'Enabled — checking…' : 'Off — local-first, no network'),
                          style: GoogleFonts.inter(
                              fontSize: 11, color: syncEnabled ? const Color(0xFF6BCB77) : Colors.grey[500])),
                      value: syncEnabled,
                      activeThumbColor: const Color(0xFF8B7FF5),
                      onChanged: (v) async {
                        if (v) {
                          Navigator.pop(c);
                          _openPairing();
                        } else {
                          await syncService?.unpair();
                          setState(() {
                            syncEnabled = false;
                            syncStatus = 'Offline — sync off';
                          });
                        }
                      }),
                  const SizedBox(height: 4),
                  Row(children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(c);
                        _openPairing();
                      },
                      icon: const Icon(Icons.link, size: 14),
                      label: Text(syncEnabled ? 'Manage pairing' : 'Pair home server',
                          style: GoogleFonts.inter(fontSize: 11)),
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Color(0xFF2A2835))),
                    ),
                    if (syncEnabled) ...[
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: () async {
                          setState(() => syncStatus = 'Syncing…');
                          try {
                            await syncService?.pull();
                            if (mounted) setState(() => syncStatus = 'Synced ✓');
                          } catch (e) {
                            if (mounted) setState(() => syncStatus = 'Sync failed: $e');
                          }
                        },
                        icon: const Icon(Icons.sync, size: 14),
                        label: Text('Sync now', style: GoogleFonts.inter(fontSize: 11)),
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B7FF5)),
                      ),
                    ],
                  ]),
                  Text('Appearance',
                      style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: [
                    ChoiceChip(
                        label: Text('Dark',
                            style: GoogleFonts.inter(fontSize: 12)),
                        selected: widget.themeModeStr == 'dark',
                        onSelected: (_) {
                          widget.onThemeChanged?.call('dark');
                          Navigator.pop(c);
                          _showSettings();
                        },
                        selectedColor: const Color(0xFF8B7FF5),
                        backgroundColor: const Color(0xFF252433),
                        labelStyle: TextStyle(
                            color: widget.themeModeStr == 'dark'
                                ? Colors.white
                                : Colors.grey[300])),
                    ChoiceChip(
                        label: Text('Light',
                            style: GoogleFonts.inter(fontSize: 12)),
                        selected: widget.themeModeStr == 'light',
                        onSelected: (_) {
                          widget.onThemeChanged?.call('light');
                          Navigator.pop(c);
                          _showSettings();
                        },
                        selectedColor: const Color(0xFF8B7FF5),
                        backgroundColor: const Color(0xFF252433),
                        labelStyle: TextStyle(
                            color: widget.themeModeStr == 'light'
                                ? Colors.white
                                : Colors.grey[300])),
                    ChoiceChip(
                        label: Text('System',
                            style: GoogleFonts.inter(fontSize: 12)),
                        selected: widget.themeModeStr == 'system',
                        onSelected: (_) {
                          widget.onThemeChanged?.call('system');
                          Navigator.pop(c);
                          _showSettings();
                        },
                        selectedColor: const Color(0xFF8B7FF5),
                        backgroundColor: const Color(0xFF252433),
                        labelStyle: TextStyle(
                            color: widget.themeModeStr == 'system'
                                ? Colors.white
                                : Colors.grey[300])),
                  ]),
                  const SizedBox(height: 12),
                  ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading:
                          const Icon(Icons.text_fields, color: Colors.white70),
                      title: Text('OCR engine',
                          style: GoogleFonts.inter(
                              color: Colors.white, fontSize: 13)),
                      subtitle: Text(
                          ocrService == null
                              ? 'Loading…'
                              : (ocrService is NoopOcr
                                  ? 'Noop (install tesseract)'
                                  : 'Tesseract available'),
                          style: GoogleFonts.jetBrainsMono(
                              fontSize: 11, color: Colors.grey[500]))),
                  const SizedBox(height: 8),
                  Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                          color: const Color(0xFF0E0D12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF2A2835))),
                      child: Text(
                          'Vault is truth per device. Sync is optional background merge; disable and app is 100% offline. Autosave after 1.4s, Ctrl+S to save immediately.',
                          style: GoogleFonts.inter(
                              fontSize: 11, color: Colors.grey[500]))),
                ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text('Close',
                  style: GoogleFonts.inter(color: const Color(0xFF8B7FF5))))
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const paper = Color(0xFF0E0D12);
    const bg = Color(0xFF14131A);
    const line = Color(0xFF2A2835);
    final layout = adaptiveLayout(context);
    if (layout == AdaptiveLayout.phone) return _buildPhoneScaffold(context, paper, bg, line);
    if (layout == AdaptiveLayout.tabletPortrait || layout == AdaptiveLayout.tabletLandscape) {
      return _buildTabletScaffold(context, paper, bg, line, isPortrait: context.isPortrait);
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
            _createTyped(),
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            _showCommandPalette(),
        const SingleActivator(LogicalKeyboardKey.keyG, control: true): _openMap,
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () =>
            _save(),
        const SingleActivator(LogicalKeyboardKey.keyS,
            control: true, shift: true): () => _save(),
        const SingleActivator(LogicalKeyboardKey.keyB, control: true): () =>
            setState(() => preview = !preview),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: paper,
          body: _isLoading
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.2, color: Color(0xFF8B7FF5))),
                  const SizedBox(height: 14),
                  Text('Loading vault…',
                      style: GoogleFonts.inter(
                          color: Colors.grey[500], fontSize: 13)),
                  Text(widget.vault.path,
                      style: GoogleFonts.jetBrainsMono(
                          color: Colors.grey[600], fontSize: 11)),
                ]))
              : _loadError != null
                  ? Center(
                      child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                              color: const Color(0xFF1E1D26),
                              borderRadius: BorderRadius.circular(14),
                              border:
                                  Border.all(color: const Color(0xFF2A2835))),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.error_outline,
                                color: Colors.redAccent),
                            const SizedBox(height: 10),
                            Text('Failed to load vault',
                                style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            Text(_loadError!,
                                style: GoogleFonts.jetBrainsMono(
                                    color: Colors.grey[500], fontSize: 11)),
                            const SizedBox(height: 12),
                            FilledButton(
                                onPressed: _load,
                                style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF8B7FF5)),
                                child: const Text('Retry')),
                          ])))
                  : Row(children: [
                      if (railVisible)
                        Container(
                          width: 64,
                          decoration: BoxDecoration(
                              color: const Color(0xFF0E0D12),
                              border: Border(right: BorderSide(color: line))),
                          child: Column(children: [
                            const SizedBox(height: 10),
                            Row(children: [
                              const Spacer(),
                              IconButton(
                                  icon: const Icon(Icons.chevron_left,
                                      size: 14, color: Colors.grey),
                                  onPressed: () =>
                                      setState(() => railVisible = false),
                                  tooltip: 'Hide rail',
                                  style: IconButton.styleFrom(
                                      minimumSize: const Size(22, 22),
                                      padding: EdgeInsets.zero)),
                              const SizedBox(width: 4)
                            ]),
                            Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                    gradient: const LinearGradient(colors: [
                                      Color(0xFF8B7FF5),
                                      Color(0xFF6C5CE7)
                                    ]),
                                    borderRadius: BorderRadius.circular(10),
                                    boxShadow: [
                                      BoxShadow(
                                          color: Color(0xFF8B7FF5),
                                          blurRadius: 10)
                                    ]),
                                child: const Center(
                                    child: Text('◈',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700)))),
                            const SizedBox(height: 18),
                            _railBtn(Icons.add, 'New note', true, _createTyped),
                            _railBtn(
                                Icons.article_outlined,
                                'Notes',
                                selectedTab == AppTab.notes,
                                () =>
                                    setState(() => selectedTab = AppTab.notes)),
                            _railBtn(Icons.hub, 'Map',
                                selectedTab == AppTab.map, _openMap),
                            _railBtn(Icons.folder_outlined, 'Files',
                                selectedTab == AppTab.files, _openFiles,
                                badge: orphans.isNotEmpty
                                    ? '${orphans.length}'
                                    : null,
                                badgeColor: Colors.amber.shade700),
                            _railBtn(Icons.camera_alt_outlined, 'Capture',
                                false, _showCapture),
                            const Spacer(),
                            Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                    color: const Color(0xFF1E1D26),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: line)),
                                child: IconButton(
                                    icon: Icon(
                                        inspectorOpen
                                            ? Icons.view_sidebar
                                            : Icons.view_sidebar_outlined,
                                        size: 14,
                                        color: Colors.grey[400]),
                                    onPressed: () => setState(
                                        () => inspectorOpen = !inspectorOpen),
                                    tooltip: inspectorOpen
                                        ? 'Hide inspector'
                                        : 'Show inspector',
                                    padding: EdgeInsets.zero)),
                            const SizedBox(height: 8),
                            InkWell(
                                onTap: _showSettings,
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                        color: syncEnabled
                                            ? const Color(0xFF1A2E1F)
                                            : const Color(0xFF1E1D26),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: syncEnabled
                                                ? const Color(0xFF2A4A2E)
                                                : line)),
                                    child: Icon(Icons.settings,
                                        size: 14,
                                        color: syncEnabled
                                            ? const Color(0xFF6BCB77)
                                            : Colors.grey[500]))),
                            const SizedBox(height: 8),
                            Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                    color: syncEnabled
                                        ? const Color(0xFF6BCB77)
                                        : Colors.grey[700],
                                    shape: BoxShape.circle,
                                    boxShadow: syncEnabled
                                        ? [
                                            BoxShadow(
                                                color: const Color(0xFF6BCB77),
                                                blurRadius: 6)
                                          ]
                                        : null)),
                            const SizedBox(height: 12),
                          ]),
                        )
                      else
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () => setState(() => railVisible = true),
                            child: Container(
                                width: 18,
                                decoration: BoxDecoration(
                                    color: const Color(0xFF0E0D12),
                                    border:
                                        Border(right: BorderSide(color: line))),
                                child: Center(
                                    child: Icon(Icons.chevron_right,
                                        size: 14, color: Colors.grey[500]))),
                          ),
                        ),
                      // ── Middle list pane ──
                      if (selectedTab == AppTab.notes && listVisible)
                        Container(
                          width: sidebarWidth,
                          decoration: BoxDecoration(
                              color: bg,
                              border: Border(right: BorderSide(color: line))),
                          child: Column(children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
                              child: Row(children: [
                                Text('Notes',
                                    style: GoogleFonts.inter(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                        color: Colors.white)),
                                const SizedBox(width: 8),
                                Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                        color: const Color(0xFF1E1D26),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: line)),
                                    child: Text('${filtered.length}',
                                        style: GoogleFonts.jetBrainsMono(
                                            fontSize: 10,
                                            color: Colors.grey[400]))),
                                const Spacer(),
                                IconButton(
                                    icon: const Icon(Icons.close,
                                        size: 14, color: Colors.grey),
                                    onPressed: () =>
                                        setState(() => listVisible = false),
                                    tooltip: 'Hide list',
                                    style: IconButton.styleFrom(
                                        minimumSize: const Size(22, 22),
                                        padding: EdgeInsets.zero)),
                              ]),
                            ),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                  color: const Color(0xFF1E1D26),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                      color: searchFocused
                                          ? const Color(0xFF8B7FF5)
                                          : line,
                                      width: searchFocused ? 1.2 : 1),
                                  boxShadow: searchFocused
                                      ? [
                                          BoxShadow(
                                              color: const Color(0xFF8B7FF5)
                                                  .withValues(alpha: 0.18),
                                              blurRadius: 14,
                                              spreadRadius: 1)
                                        ]
                                      : null),
                              child: TextField(
                                controller: searchCtrl,
                                focusNode: searchFocus,
                                onChanged: (v) => setState(() => query = v),
                                style: GoogleFonts.inter(
                                    fontSize: 13, color: Colors.white),
                                decoration: InputDecoration(
                                    hintText: 'Search notes, tags, OCR…',
                                    hintStyle: GoogleFonts.inter(
                                        fontSize: 13, color: Colors.grey[500]),
                                    prefixIcon: Icon(Icons.search,
                                        size: 18,
                                        color: searchFocused
                                            ? const Color(0xFF8B7FF5)
                                            : Colors.grey[600]),
                                    suffixIcon: query.isNotEmpty
                                        ? IconButton(
                                            icon: Icon(Icons.clear,
                                                size: 16,
                                                color: Colors.grey[500]),
                                            onPressed: () {
                                              searchCtrl.clear();
                                              setState(() => query = '');
                                            })
                                        : null,
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(
                                        vertical: 11, horizontal: 4),
                                    isDense: true),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(children: [
                                    _pill(
                                        'All',
                                        activeFilter == 'all',
                                        () => setState(
                                            () => activeFilter = 'all')),
                                    const SizedBox(width: 6),
                                    _pill(
                                        'Handwritten',
                                        activeFilter == 'handwritten',
                                        () => setState(() =>
                                            activeFilter = 'handwritten')),
                                    const SizedBox(width: 6),
                                    _pill(
                                        '#physics',
                                        activeFilter == 'physics',
                                        () => setState(
                                            () => activeFilter = 'physics'))
                                  ])),
                            ),
                            const SizedBox(height: 10),
                            Divider(height: 1, color: line),
                            Expanded(
                              child: filtered.isEmpty
                                  ? Center(
                                      child: Padding(
                                          padding: const EdgeInsets.all(16),
                                          child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.note_outlined,
                                                    color: Colors.grey[700],
                                                    size: 28),
                                                const SizedBox(height: 8),
                                                Text(
                                                    query.isEmpty
                                                        ? 'No notes yet'
                                                        : 'No matches for "$query"',
                                                    style: GoogleFonts.inter(
                                                        color: Colors.grey[600],
                                                        fontSize: 12),
                                                    textAlign:
                                                        TextAlign.center),
                                                if (query.isEmpty) ...[
                                                  const SizedBox(height: 10),
                                                  OutlinedButton(
                                                      onPressed: _createTyped,
                                                      style: OutlinedButton
                                                          .styleFrom(
                                                              side: BorderSide(
                                                                  color: line),
                                                              foregroundColor:
                                                                  Colors.white),
                                                      child: Text(
                                                          'Create first note',
                                                          style:
                                                              GoogleFonts.inter(
                                                                  fontSize:
                                                                      12)))
                                                ] else
                                                  TextButton(
                                                      onPressed: () {
                                                        searchCtrl.clear();
                                                        setState(
                                                            () => query = '');
                                                      },
                                                      child: Text(
                                                          'Clear search',
                                                          style: GoogleFonts.inter(
                                                              fontSize: 12,
                                                              color: const Color(
                                                                  0xFF8B7FF5))))
                                              ])).animate().fadeIn())
                                  : GroupedList(
                                      notes: filtered,
                                      activeId: active?.id,
                                      onOpen: _open),
                            ),
                          ]),
                        ),
                      if (selectedTab == AppTab.notes && listVisible)
                        MouseRegion(
                          cursor: SystemMouseCursors.resizeColumn,
                          child: GestureDetector(
                            onPanUpdate: (d) async {
                              final newW = (sidebarWidth + d.delta.dx)
                                  .clamp(220.0, 420.0);
                              setState(() => sidebarWidth = newW);
                              await VaultConfig.setSidebarWidth(newW);
                            },
                            child: Container(
                                width: 5,
                                color: Colors.transparent,
                                child: Center(
                                    child: Container(width: 1, color: line))),
                          ),
                        )
                      else if (selectedTab == AppTab.notes && !listVisible)
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () => setState(() => listVisible = true),
                            child: Container(
                                width: 18,
                                decoration: BoxDecoration(
                                    color: const Color(0xFF14131A),
                                    border:
                                        Border(right: BorderSide(color: line))),
                                child: Center(
                                    child: Icon(Icons.chevron_right,
                                        size: 14, color: Colors.grey[500]))),
                          ),
                        ),
                      Expanded(
                        child: selectedTab == AppTab.map
                            ? _buildMapTab(line)
                            : selectedTab == AppTab.files
                                ? _buildFilesTab(line)
                                : active == null
                                    ? Center(
                                        child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                            Icon(Icons.article_outlined,
                                                size: 40,
                                                color: Colors.grey[800]),
                                            const SizedBox(height: 12),
                                            Text('No note selected',
                                                style: GoogleFonts.inter(
                                                    color: Colors.grey[600],
                                                    fontSize: 14,
                                                    fontWeight:
                                                        FontWeight.w600)),
                                            const SizedBox(height: 6),
                                            Text(
                                                'Select a note or create one with Ctrl+N',
                                                style: GoogleFonts.inter(
                                                    color: Colors.grey[700],
                                                    fontSize: 12)),
                                            const SizedBox(height: 16),
                                            FilledButton.icon(
                                                onPressed: _createTyped,
                                                icon: const Icon(Icons.add,
                                                    size: 16),
                                                label: Text('New note',
                                                    style: GoogleFonts.inter(
                                                        fontSize: 12)),
                                                style: FilledButton.styleFrom(
                                                    backgroundColor:
                                                        const Color(
                                                            0xFF8B7FF5))),
                                          ]).animate().fadeIn())
                                    : Column(children: [
                                        Container(
                                          height: 44,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 16),
                                          decoration: BoxDecoration(
                                              color: const Color(0xFF0E0D12),
                                              border: Border(
                                                  bottom:
                                                      BorderSide(color: line))),
                                          child: Row(children: [
                                            Expanded(
                                                child: Text(active!.path,
                                                    style: GoogleFonts
                                                        .jetBrainsMono(
                                                            fontSize: 11,
                                                            color: Colors
                                                                .grey[500]),
                                                    overflow:
                                                        TextOverflow.ellipsis)),
                                            const SizedBox(width: 12),
                                            Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 4),
                                                decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFF1E1D26),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            20),
                                                    border: Border.all(
                                                        color: isDirty
                                                            ? Colors
                                                                .amber.shade800
                                                            : line)),
                                                child: Row(children: [
                                                  Container(
                                                      width: 6,
                                                      height: 6,
                                                      decoration: BoxDecoration(
                                                          color: isSaving
                                                              ? Colors.amber
                                                              : (isDirty
                                                                  ? Colors.amber
                                                                      .shade400
                                                                  : const Color(
                                                                      0xFF6BCB77)),
                                                          shape:
                                                              BoxShape.circle)),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                      isSaving
                                                          ? 'Saving…'
                                                          : (isDirty
                                                              ? 'Unsaved · Ctrl+S'
                                                              : 'Saved'),
                                                      style: GoogleFonts.inter(
                                                          fontSize: 11,
                                                          color: Colors
                                                              .grey[300])),
                                                ])),
                                            const SizedBox(width: 12),
                                            Container(
                                              decoration: BoxDecoration(
                                                  color:
                                                      const Color(0xFF1E1D26),
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                  border:
                                                      Border.all(color: line)),
                                              child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    _segBtn(
                                                        'Source',
                                                        !preview,
                                                        () => setState(() =>
                                                            preview = false)),
                                                    _segBtn(
                                                        'Preview',
                                                        preview,
                                                        () => setState(() =>
                                                            preview = true)),
                                                  ]),
                                            ),
                                            const SizedBox(width: 8),
                                            FilledButton(
                                                    onPressed: isSaving
                                                        ? null
                                                        : () => _save(),
                                                    style: FilledButton.styleFrom(
                                                        backgroundColor: isDirty
                                                            ? const Color(
                                                                0xFF8B7FF5)
                                                            : const Color(
                                                                0xFF2A2835),
                                                        foregroundColor:
                                                            Colors.white,
                                                        minimumSize:
                                                            const Size(68, 32),
                                                        shape: RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                    12)),
                                                        elevation: 0),
                                                    child: Text(isSaving ? 'Saving…' : 'Save',
                                                        style: GoogleFonts.inter(
                                                            fontSize: 12,
                                                            fontWeight: FontWeight
                                                                .w600)))
                                                .animate(
                                                    target: isDirty ? 1 : 0)
                                                .scale(
                                                    begin:
                                                        const Offset(0.98, 0.98),
                                                    end: const Offset(1, 1),
                                                    duration: 180.ms),
                                            const SizedBox(width: 8),
                                            IconButton(
                                                onPressed: _deleteActive,
                                                icon: const Icon(
                                                    Icons.delete_outline,
                                                    size: 18,
                                                    color: Colors.grey),
                                                tooltip: 'Delete',
                                                style: IconButton.styleFrom(
                                                    minimumSize: const Size(32,
                                                        32),
                                                    backgroundColor:
                                                        const Color(0xFF1E1D26),
                                                    shape:
                                                        RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        10),
                                                            side: BorderSide(
                                                                color: line)))),
                                          ]),
                                        ),
                                        Expanded(
                                          child: SingleChildScrollView(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 32, vertical: 24),
                                            child: Align(
                                              alignment: Alignment.topCenter,
                                              child: ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                        maxWidth: 640),
                                                child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      TextField(
                                                              controller:
                                                                  titleCtrl,
                                                              style: GoogleFonts.inter(
                                                                  fontSize: 28,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  height: 1.15,
                                                                  color: Colors
                                                                      .white),
                                                              decoration: InputDecoration(
                                                                  border:
                                                                      InputBorder
                                                                          .none,
                                                                  hintText:
                                                                      'Title',
                                                                  hintStyle: GoogleFonts.inter(
                                                                      color: Colors
                                                                              .grey[
                                                                          700]),
                                                                  isDense:
                                                                      true),
                                                              maxLines: null)
                                                          .animate()
                                                          .fadeIn(
                                                              duration: 260.ms)
                                                          .slideY(
                                                              begin: 0.04,
                                                              end: 0),
                                                      const SizedBox(
                                                          height: 10),
                                                      Wrap(
                                                              spacing: 6,
                                                              runSpacing: 6,
                                                              children: [
                                                            ...active!.tags.map((t) =>
                                                                Chip(
                                                                  label: Text(
                                                                      '#$t',
                                                                      style: GoogleFonts.jetBrainsMono(
                                                                          fontSize:
                                                                              11,
                                                                          color:
                                                                              Colors.white)),
                                                                  backgroundColor:
                                                                      const Color(
                                                                          0xFF252433),
                                                                  side: BorderSide(
                                                                      color:
                                                                          line),
                                                                  visualDensity:
                                                                      VisualDensity
                                                                          .compact,
                                                                  materialTapTargetSize:
                                                                      MaterialTapTargetSize
                                                                          .shrinkWrap,
                                                                  deleteIcon: Icon(
                                                                      Icons
                                                                          .close,
                                                                      size: 14,
                                                                      color: Colors
                                                                              .grey[
                                                                          400]),
                                                                  onDeleted:
                                                                      () async {
                                                                    final newTags = active!
                                                                        .tags
                                                                        .where((x) =>
                                                                            x !=
                                                                            t)
                                                                        .toList();
                                                                    await widget
                                                                        .vault
                                                                        .updateNote(
                                                                            active!,
                                                                            newTags:
                                                                                newTags);
                                                                    await _load();
                                                                  },
                                                                ).animate().scale(
                                                                    delay: (active!.tags.indexOf(t) *
                                                                            40)
                                                                        .ms,
                                                                    duration:
                                                                        200.ms)),
                                                            ActionChip(
                                                              label: Text(
                                                                  '+ tag',
                                                                  style: GoogleFonts.inter(
                                                                      fontSize:
                                                                          11,
                                                                      color: Colors
                                                                              .grey[
                                                                          300])),
                                                              backgroundColor:
                                                                  const Color(
                                                                      0xFF1E1D26),
                                                              side: BorderSide(
                                                                  color: line,
                                                                  style:
                                                                      BorderStyle
                                                                          .solid),
                                                              onPressed:
                                                                  () async {
                                                                final c =
                                                                    TextEditingController();
                                                                final nt = await showDialog<
                                                                        String>(
                                                                    context:
                                                                        context,
                                                                    builder: (d) =>
                                                                        AlertDialog(
                                                                            backgroundColor:
                                                                                const Color(0xFF1E1D26),
                                                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: line)),
                                                                            title: Text('Add tag', style: GoogleFonts.inter(color: Colors.white)),
                                                                            content: TextField(controller: c, autofocus: true, style: GoogleFonts.inter(color: Colors.white), decoration: InputDecoration(hintText: 'physics', hintStyle: GoogleFonts.inter(color: Colors.grey[600]), enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: line)))),
                                                                            actions: [
                                                                              TextButton(onPressed: () => Navigator.pop(d), child: Text('Cancel', style: GoogleFonts.inter(color: Colors.grey[400]))),
                                                                              FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B7FF5)), onPressed: () => Navigator.pop(d, c.text.trim()), child: Text('Add', style: GoogleFonts.inter(color: Colors.white))),
                                                                            ]));
                                                                if (nt !=
                                                                        null &&
                                                                    nt.isNotEmpty) {
                                                                  final newTags =
                                                                      {
                                                                    ...active!
                                                                        .tags,
                                                                    nt.replaceAll(
                                                                        '#', '')
                                                                  }.toList();
                                                                  await widget
                                                                      .vault
                                                                      .updateNote(
                                                                          active!,
                                                                          newTags:
                                                                              newTags);
                                                                  await _load();
                                                                }
                                                              },
                                                            ),
                                                            if (active!
                                                                .isHandwritten)
                                                              Container(
                                                                  padding: const EdgeInsets
                                                                      .symmetric(
                                                                      horizontal:
                                                                          10,
                                                                      vertical:
                                                                          5),
                                                                  decoration: BoxDecoration(
                                                                      gradient:
                                                                          LinearGradient(colors: [
                                                                        Colors
                                                                            .amber
                                                                            .shade700,
                                                                        Colors
                                                                            .amber
                                                                            .shade600
                                                                      ]),
                                                                      borderRadius: BorderRadius.circular(20),
                                                                      boxShadow: [
                                                                        BoxShadow(
                                                                            color:
                                                                                Colors.amber.withValues(alpha: 0.25),
                                                                            blurRadius: 8)
                                                                      ]),
                                                                  child: Row(
                                                                      mainAxisSize:
                                                                          MainAxisSize
                                                                              .min,
                                                                      children: [
                                                                        Container(
                                                                            width:
                                                                                6,
                                                                            height:
                                                                                6,
                                                                            decoration:
                                                                                const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
                                                                        const SizedBox(
                                                                            width:
                                                                                6),
                                                                        Text(
                                                                            'handwritten',
                                                                            style: GoogleFonts.inter(
                                                                                fontSize: 11,
                                                                                fontWeight: FontWeight.w600,
                                                                                color: Colors.white)),
                                                                      ])),
                                                          ])
                                                          .animate()
                                                          .fadeIn(delay: 80.ms),
                                                      Text('Updated ${active!.frontmatter['updated'] ?? ''} · ${active!.id.substring(0, 8)}',
                                                              style: GoogleFonts
                                                                  .jetBrainsMono(
                                                                      fontSize:
                                                                          11,
                                                                      color: Colors
                                                                              .grey[
                                                                          600]))
                                                          .animate()
                                                          .fadeIn(
                                                              delay: 120.ms),
                                                      const SizedBox(
                                                          height: 18),
                                                      AnimatedSwitcher(
                                                        duration:
                                                            const Duration(
                                                                milliseconds:
                                                                    260),
                                                        switchInCurve:
                                                            Curves.easeOutCubic,
                                                        switchOutCurve:
                                                            Curves.easeInCubic,
                                                        transitionBuilder: (child, anim) => FadeTransition(
                                                            opacity: anim,
                                                            child: SlideTransition(
                                                                position: Tween<
                                                                            Offset>(
                                                                        begin: const Offset(
                                                                            0,
                                                                            0.03),
                                                                        end: Offset
                                                                            .zero)
                                                                    .animate(
                                                                        anim),
                                                                child: child)),
                                                        child: !preview
                                                            ? CompositedTransformTarget(
                                                                link:
                                                                    _autocompleteLink,
                                                                child:
                                                                    KeyboardListener(
                                                                  focusNode:
                                                                      FocusNode(),
                                                                  onKeyEvent:
                                                                      (e) {
                                                                    if (_handleAutocompleteKey(
                                                                        e)) {}
                                                                  },
                                                                  child:
                                                                      TextField(
                                                                    key: const ValueKey(
                                                                        'source'),
                                                                    controller:
                                                                        bodyCtrl,
                                                                    focusNode:
                                                                        bodyFocus,
                                                                    maxLines:
                                                                        null,
                                                                    style: GoogleFonts.jetBrainsMono(
                                                                        fontSize:
                                                                            14,
                                                                        height:
                                                                            1.75,
                                                                        color: Colors
                                                                            .grey[200]),
                                                                    decoration: InputDecoration(
                                                                        border: InputBorder
                                                                            .none,
                                                                        hintText:
                                                                            r'Write markdown… [[wikilink]] #tag  •  $a^2$ for math — ↑↓ Enter for autocomplete',
                                                                        hintStyle: GoogleFonts.jetBrainsMono(
                                                                            color:
                                                                                Colors.grey[700],
                                                                            fontSize: 13)),
                                                                    onChanged: (_) =>
                                                                        setState(
                                                                            () {}),
                                                                  ),
                                                                ),
                                                              )
                                                            : _MathPreview(
                                                                key: const ValueKey(
                                                                    'preview'),
                                                                text: bodyCtrl
                                                                    .text,
                                                                vaultPath:
                                                                    widget.vault
                                                                        .path),
                                                      ),
                                                      if (active!
                                                          .isHandwritten) ...[
                                                        const SizedBox(height: 22),
                                                        _HandwrittenCard(
                                                                vault: widget.vault,
                                                                note: active!,
                                                                ocrService: ocrService,
                                                                ocrQueue: ocrQueue,
                                                                onUpdate: _load)
                                                            .animate()
                                                            .fadeIn(delay: 180.ms)
                                                            .slideY(begin: 0.04, end: 0),
                                                      ],
                                                      const SizedBox(
                                                          height: 30),
                                                      Divider(color: line)
                                                          .animate()
                                                          .fadeIn(
                                                              delay: 200.ms),
                                                      const SizedBox(
                                                          height: 14),
                                                      Text('CONNECTIONS',
                                                              style: GoogleFonts.inter(
                                                                  fontSize: 10,
                                                                  letterSpacing:
                                                                      1.2,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: Colors
                                                                          .grey[
                                                                      500]))
                                                          .animate()
                                                          .fadeIn(
                                                              delay: 220.ms),
                                                      const SizedBox(
                                                          height: 10),
                                                      Wrap(
                                                          spacing: 8,
                                                          runSpacing: 8,
                                                          children: [
                                                            ...active!.links
                                                                .asMap()
                                                                .entries
                                                                .map((e) =>
                                                                    ActionChip(
                                                                      label: Text(
                                                                          e
                                                                              .value,
                                                                          style: GoogleFonts.inter(
                                                                              fontSize: 12,
                                                                              color: Colors.white)),
                                                                      avatar: const Icon(
                                                                          Icons
                                                                              .link,
                                                                          size:
                                                                              14,
                                                                          color:
                                                                              Color(0xFF8B7FF5)),
                                                                      backgroundColor:
                                                                          const Color(
                                                                              0xFF1E1D26),
                                                                      side: BorderSide(
                                                                          color:
                                                                              const Color(0xFF8B7FF5).withValues(alpha: 0.35)),
                                                                      onPressed:
                                                                          () {
                                                                        final l =
                                                                            e.value;
                                                                        final target = notes
                                                                            .where((n) =>
                                                                                n.id == l ||
                                                                                n.title.toLowerCase().contains(l.toLowerCase()) ||
                                                                                n.path.toLowerCase().contains(l.toLowerCase()))
                                                                            .toList();
                                                                        if (target
                                                                            .isNotEmpty)
                                                                          _open(
                                                                              target.first);
                                                                      },
                                                                    )
                                                                        .animate(
                                                                            delay:
                                                                                (e.key * 50).ms)
                                                                        .fadeIn()
                                                                        .scale()),
                                                            if (active!
                                                                .links.isEmpty)
                                                              Text('No links yet — type [[ to link ideas',
                                                                      style: GoogleFonts.inter(
                                                                          fontSize:
                                                                              12,
                                                                          color:
                                                                              Colors.grey[600]))
                                                                  .animate()
                                                                  .fadeIn(),
                                                          ]),
                                                      const SizedBox(
                                                          height: 14),
                                                      ..._backlinks()
                                                          .asMap()
                                                          .entries
                                                          .map((e) => Container(
                                                                margin:
                                                                    const EdgeInsets
                                                                        .only(
                                                                        bottom:
                                                                            8),
                                                                padding:
                                                                    const EdgeInsets
                                                                        .all(
                                                                        12),
                                                                decoration: BoxDecoration(
                                                                    color: const Color(
                                                                        0xFF1A1820),
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                            12),
                                                                    border: Border.all(
                                                                        color:
                                                                            line)),
                                                                child: InkWell(
                                                                  onTap: () =>
                                                                      _open(e
                                                                          .value),
                                                                  borderRadius:
                                                                      BorderRadius
                                                                          .circular(
                                                                              10),
                                                                  child: Row(
                                                                      children: [
                                                                        Expanded(
                                                                            child: Column(
                                                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                                                children: [
                                                                              Text(e.value.title, style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
                                                                              Text(e.value.body.replaceAll('\n', ' ').take(72), style: GoogleFonts.inter(fontSize: 11.5, color: Colors.grey[500], height: 1.4), maxLines: 1, overflow: TextOverflow.ellipsis),
                                                                            ])),
                                                                        Container(
                                                                            padding:
                                                                                const EdgeInsets.all(6),
                                                                            decoration: BoxDecoration(color: const Color(0xFF8B7FF5).withValues(alpha: 0.15), shape: BoxShape.circle),
                                                                            child: const Icon(Icons.arrow_forward, size: 14, color: Color(0xFF8B7FF5))),
                                                                      ]),
                                                                ),
                                                              )
                                                                  .animate(
                                                                      delay: (e.key *
                                                                              70)
                                                                          .ms)
                                                                  .fadeIn()
                                                                  .slideX(
                                                                      begin:
                                                                          0.04,
                                                                      end: 0)),
                                                    ]),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ]),
                      ),
                      if (inspectorOpen)
                        InspectorPane(
                          note: active,
                          assets: assets,
                          orphans: orphans,
                          ocrTextCache: ocrTextCache,
                          onClose: () => setState(() => inspectorOpen = false),
                        ),
                    ]),
        ),
      ),
    );
  }

  Widget _pill(String label, bool selected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.violet : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border:
              Border.all(color: selected ? AppColors.violet : AppColors.line),
          boxShadow: selected
              ? [
                  BoxShadow(
                      color: AppColors.violet.withValues(alpha: 0.24),
                      blurRadius: 10,
                      offset: const Offset(0, 2))
                ]
              : null,
        ),
        child: Text(label,
            style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : Colors.grey[400])),
      ),
    );
  }

  Widget _segBtn(String label, bool selected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
            color: selected ? const Color(0xFF8B7FF5) : Colors.transparent,
            borderRadius: BorderRadius.circular(20)),
        child: Text(label,
            style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : Colors.grey[500])),
      ),
    );
  }

  Widget _railBtn(IconData icon, String tip, bool primary, VoidCallback onTap,
      {String? badge, Color? badgeColor}) {
    final btn = IconButton(
      icon: Icon(icon,
          size: 18, color: primary ? Colors.white : Colors.grey[400]),
      onPressed: onTap,
      tooltip: tip,
      style: IconButton.styleFrom(
          backgroundColor:
              primary ? const Color(0xFF8B7FF5) : const Color(0xFF1E1D26),
          foregroundColor: Colors.white,
          minimumSize: const Size(36, 36),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                  color: primary
                      ? const Color(0xFF8B7FF5)
                      : const Color(0xFF2A2835)))),
    );
    if (badge == null)
      return Padding(padding: const EdgeInsets.only(bottom: 8), child: btn);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Badge(
          label: Text(badge,
              style: GoogleFonts.inter(fontSize: 9, color: Colors.white)),
          backgroundColor: badgeColor ?? Colors.amber.shade700,
          child: btn),
    );
  }


  Widget _buildMapTab(Color line) {
    return LayoutBuilder(builder: (context, c) {
      final isPhone = MediaQuery.sizeOf(context).width < 600;
      return Column(children: [
        Container(
            height: isPhone ? 52 : 44,
            padding: EdgeInsets.symmetric(horizontal: isPhone ? 12 : 16),
            decoration: BoxDecoration(
                color: const Color(0xFF0E0D12),
                border: Border(bottom: BorderSide(color: line))),
            child: Row(children: [
              Icon(Icons.hub, size: 16, color: const Color(0xFF8B7FF5)),
              const SizedBox(width: 8),
              Text('Map',
                  style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white)),
              if (!isPhone) ...[
                const SizedBox(width: 8),
                Flexible(child: Text('· ${notes.length} notes · ${assets.length} assets', style: GoogleFonts.jetBrainsMono(fontSize: 11, color: Colors.grey[500]), overflow: TextOverflow.ellipsis)),
              ],
              const Spacer(),
              if (!isPhone)
                FilledButton.icon(
                    onPressed: () => setState(() => selectedTab = AppTab.notes),
                    icon: const Icon(Icons.article_outlined, size: 14),
                    label: Text('Back to notes', style: GoogleFonts.inter(fontSize: 11)),
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1E1D26),
                        foregroundColor: Colors.white,
                        side: BorderSide(color: line),
                        minimumSize: const Size(0, 32)))
              else
                IconButton(
                    icon: const Icon(Icons.article_outlined, size: 18, color: Colors.white),
                    tooltip: 'Back to notes',
                    onPressed: () => setState(() => selectedTab = AppTab.notes),
                    style: IconButton.styleFrom(backgroundColor: const Color(0xFF1E1D26), side: BorderSide(color: line))),
              const SizedBox(width: 8),
              IconButton(
                  icon: const Icon(Icons.close, size: 16, color: Colors.grey),
                  tooltip: 'Close map',
                  onPressed: () => setState(() => selectedTab = AppTab.notes),
                  style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF1E1D26),
                      side: BorderSide(color: line)))
            ])),
        Expanded(
            child: GraphPage(
                notes: notes,
                showHeader: false,
                onSelect: (id) {
                  final found = notes.where((n) => n.id == id).toList();
                  if (found.isNotEmpty) {
                    setState(() => selectedTab = AppTab.notes);
                    _open(found.first);
                  }
                })),
      ]);
    });
  }

  Widget _buildFilesTab(Color line) {
    return LayoutBuilder(builder: (context, c) {
      final w = MediaQuery.sizeOf(context).width;
      final isPhone = w < 600;
      final isTablet = w >= 600;
      // Samsung Notes Files: grid on tablet, list on phone
      final useGrid = isTablet && assets.length > 2 && !isPhone;
      return Column(children: [
        Container(
            height: isPhone ? 52 : 44,
            padding: EdgeInsets.symmetric(horizontal: isPhone ? 12 : 16),
            decoration: BoxDecoration(
                color: const Color(0xFF0E0D12),
                border: Border(bottom: BorderSide(color: line))),
            child: Row(children: [
              Icon(Icons.folder_outlined, size: 16, color: Colors.grey[400]),
              const SizedBox(width: 8),
              Text('Files', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
              if (!isPhone) ...[
                const SizedBox(width: 8),
                Flexible(child: Text('assets/ · ${assets.length} files', style: GoogleFonts.jetBrainsMono(fontSize: 11, color: Colors.grey[500]), overflow: TextOverflow.ellipsis)),
              ],
              const Spacer(),
              if (orphans.isNotEmpty)
                Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                        color: Colors.amber.shade900.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.amber.shade800)),
                    child: Text(isPhone ? '${orphans.length}' : '${orphans.length} orphans', style: GoogleFonts.inter(fontSize: 11, color: Colors.amber[200]))),
              const SizedBox(width: 8),
              if (!isPhone)
                FilledButton.icon(
                    onPressed: () => setState(() => selectedTab = AppTab.notes),
                    icon: const Icon(Icons.article_outlined, size: 14),
                    label: Text('Back to notes', style: GoogleFonts.inter(fontSize: 11)),
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1E1D26),
                        foregroundColor: Colors.white,
                        side: BorderSide(color: line),
                        minimumSize: const Size(0, 32)))
              else
                IconButton(
                    icon: const Icon(Icons.article_outlined, size: 18, color: Colors.white),
                    tooltip: 'Back to notes',
                    onPressed: () => setState(() => selectedTab = AppTab.notes),
                    style: IconButton.styleFrom(backgroundColor: const Color(0xFF1E1D26), side: BorderSide(color: line))),
              const SizedBox(width: 8),
              IconButton(
                  icon: const Icon(Icons.close, size: 16, color: Colors.grey),
                  tooltip: 'Close files',
                  onPressed: () => setState(() => selectedTab = AppTab.notes),
                  style: IconButton.styleFrom(backgroundColor: const Color(0xFF1E1D26), side: BorderSide(color: line)))
            ])),
        Expanded(
            child: assets.isEmpty
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.folder_open, size: isPhone ? 40 : 32, color: Colors.grey[700]),
                    const SizedBox(height: 8),
                    Text('No assets', style: GoogleFonts.inter(color: Colors.grey[600], fontSize: isPhone ? 14 : 13)),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                        onPressed: () async {
                          final res = await FilePicker.platform.pickFiles(type: FileType.any);
                          if (res != null && res.files.single.path != null) {
                            await widget.vault.copyAsset(res.files.single.path!);
                            await _loadAssets();
                          }
                        },
                        icon: const Icon(Icons.upload, size: 14),
                        label: Text('Import file', style: GoogleFonts.inter(fontSize: 12)),
                        style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: line), minimumSize: Size(0, isPhone ? 44 : 36)))
                  ]))
                : RefreshIndicator(
                    color: const Color(0xFF8B7FF5),
                    onRefresh: () async => _loadAssets(),
                    child: useGrid
                        ? GridView.builder(
                            padding: const EdgeInsets.all(12),
                            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: w >= 900 ? 4 : 3,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                              childAspectRatio: 0.88,
                            ),
                            itemCount: assets.length,
                            itemBuilder: (_, i) => _assetGridCard(assets[i], line),
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                            padding: EdgeInsets.all(isPhone ? 8 : 12),
                            itemCount: assets.length,
                            separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFF2A2835)),
                            itemBuilder: (_, i) => _assetRow(assets[i])))),
      ]);
    });
  }

  Widget _assetGridCard(AssetFile f, Color line) {
    final isOrphan = orphans.any((o) => o.relPath == f.relPath);
    final file = f.isImage ? File(p.join(widget.vault.path, f.relPath)) : null;
    final hasFile = file != null && file.existsSync();
    return InkWell(
      onTap: hasFile ? () => _revealAsset(f) : null,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(color: const Color(0xFF1E1D26), borderRadius: BorderRadius.circular(12), border: Border.all(color: isOrphan ? Colors.amber.shade700 : line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              child: hasFile && file != null
                  ? Image.file(file, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: const Color(0xFF252433), child: Icon(Icons.image, color: Colors.grey[600])))
                  : Container(color: const Color(0xFF252433), child: Icon(f.isPdf ? Icons.picture_as_pdf : Icons.insert_drive_file_outlined, color: f.isPdf ? Colors.red[300] : Colors.grey[500], size: 32)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(f.name, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text('${_formatBytes(f.bytes)}${isOrphan ? " • orphan" : ""}', style: GoogleFonts.jetBrainsMono(fontSize: 9, color: isOrphan ? Colors.amber[300] : Colors.grey[500]), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
      ),
    );
  }

  List<VaultNote> _backlinks() {
    if (active == null) return [];
    return notes
        .where((n) =>
            n.links.contains(active!.id) ||
            n.links.any(
                (l) => active!.title.toLowerCase().contains(l.toLowerCase())))
        .toList();
  }

  void _showCommandPalette() {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1E1D26),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF2A2835))),
        title: Text('Command palette — Ctrl+K',
            style: GoogleFonts.inter(color: Colors.white)),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                autofocus: true,
                style: GoogleFonts.inter(color: Colors.white),
                decoration: InputDecoration(
                    hintText: 'Type command or search…',
                    hintStyle: GoogleFonts.inter(color: Colors.grey[600]),
                    prefixIcon: const Icon(Icons.search, color: Colors.grey),
                    filled: true,
                    fillColor: const Color(0xFF0E0D12),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF2A2835))),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            const BorderSide(color: Color(0xFF2A2835)))),
                onSubmitted: (v) {
                  Navigator.pop(c);
                  setState(() => query = v);
                }),
            const SizedBox(height: 12),
            ListTile(
                leading: const Icon(Icons.note_add, color: Color(0xFF8B7FF5)),
                title: Text('New note Ctrl+N',
                    style: GoogleFonts.inter(color: Colors.white)),
                onTap: () {
                  Navigator.pop(c);
                  _createTyped();
                }),
            ListTile(
                leading: const Icon(Icons.hub, color: Color(0xFF8B7FF5)),
                title: Text('Open Map Ctrl+G',
                    style: GoogleFonts.inter(color: Colors.white)),
                onTap: () {
                  Navigator.pop(c);
                  _openMap();
                }),
            ListTile(
                leading: const Icon(Icons.camera_alt, color: Color(0xFF8B7FF5)),
                title: Text('Capture photo',
                    style: GoogleFonts.inter(color: Colors.white)),
                onTap: () {
                  Navigator.pop(c);
                  _showCapture();
                }),
            ListTile(
                leading: Icon(isDirty ? Icons.save : Icons.check,
                    color: isDirty ? Colors.amber : const Color(0xFF6BCB77)),
                title: Text(isDirty ? 'Save now Ctrl+S' : 'All saved',
                    style: GoogleFonts.inter(color: Colors.white)),
                subtitle: Text(
                    isDirty
                        ? 'Unsaved changes — autosave in 1.4s'
                        : 'No unsaved changes',
                    style: GoogleFonts.inter(
                        color: Colors.grey[500], fontSize: 12)),
                onTap: () {
                  Navigator.pop(c);
                  _save();
                }),
          ]),
        ),
      ),
    );
  }

  void _showCapture() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: BoxDecoration(
            color: const Color(0xFF1E1D26),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: const Color(0xFF2A2835))),
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey[700],
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 12),
          Text('Capture — local-first, no server needed',
              style: GoogleFonts.inter(
                  fontWeight: FontWeight.w700, color: Colors.white)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: OutlinedButton.icon(
                    icon: const Icon(Icons.edit, size: 16),
                    label: Text('Typed', style: GoogleFonts.inter(fontSize: 12)),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Color(0xFF2A2835))),
                    onPressed: () {
                      Navigator.pop(context);
                      _createTyped();
                    })),
            const SizedBox(width: 8),
            Expanded(
                child: FilledButton.icon(
                    icon: const Icon(Icons.camera_alt, size: 16),
                    label: Text('Photo', style: GoogleFonts.inter(fontSize: 12)),
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B7FF5)),
                    onPressed: _pickPhoto)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: OutlinedButton.icon(
                    icon: const Icon(Icons.picture_as_pdf, size: 16),
                    label: Text('PDF', style: GoogleFonts.inter(fontSize: 12)),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Color(0xFF2A2835))),
                    onPressed: _pickPdf)),
            const SizedBox(width: 8),
            Expanded(
                child: FilledButton.icon(
                    icon: const Icon(Icons.draw, size: 16),
                    label: Text('S Pen', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1E1D26), foregroundColor: const Color(0xFFE8B84A), side: const BorderSide(color: Color(0xFFE8B84A))),
                    onPressed: () {
                      Navigator.pop(context);
                      _createHandwritten();
                    })),
          ]),
          const SizedBox(height: 12),
          Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFF2A2835)),
                  borderRadius: BorderRadius.circular(12),
                  color: const Color(0xFF0E0D12)),
              child: Column(children: [
                Icon(Icons.image, color: Colors.grey[600], size: 20),
                const SizedBox(height: 6),
                Text(
                    'Handwritten → OCR draft + image preserved. Text searchable even before transcription.',
                    style: GoogleFonts.inter(
                        fontSize: 11, color: Colors.grey[500]),
                    textAlign: TextAlign.center),
              ])),
          const SizedBox(height: 8),
          Text(
              'OCR: ${ocrService is TesseractOcr ? 'Tesseract available' : 'Noop (install tesseract for local OCR)'}',
              style: GoogleFonts.jetBrainsMono(
                  fontSize: 11, color: Colors.grey[600])),
        ]),
      ),
    );
  }
  // ── Phone adaptive scaffold — Samsung Notes polish ──
  Widget _buildPhoneScaffold(BuildContext context, Color paper, Color bg, Color line) {
    final isNotes = selectedTab == AppTab.notes;
    final showDetail = isNotes && active != null;
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom;
    // PopScope handles Android back / swipe-back to dismiss detail instead of exiting app
    return PopScope(
      canPop: !showDetail,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && showDetail) {
          if (isDirty) _save(silent: true);
          setState(() => active = null);
        }
      },
      child: Scaffold(
        backgroundColor: paper,
        resizeToAvoidBottomInset: true,
        appBar: _isLoading || _loadError != null
            ? null
            : showDetail
                ? AppBar(
                    backgroundColor: paper,
                    surfaceTintColor: Colors.transparent,
                    elevation: 0,
                    scrolledUnderElevation: 0,
                    toolbarHeight: 48,
                    leading: IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                      tooltip: 'Back',
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        if (isDirty) _save(silent: true);
                        setState(() => active = null);
                      },
                    ),
                    title: Text(active!.title.isEmpty ? 'Untitled' : active!.title,
                        style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white), overflow: TextOverflow.ellipsis),
                    actions: [
                      Semantics(
                        button: true,
                        label: phoneEditorTab == 1 ? 'Switch to edit' : 'Switch to preview',
                        child: IconButton(
                          icon: Icon(phoneEditorTab == 1 ? Icons.edit_outlined : Icons.visibility_outlined, color: Colors.grey[400], size: 20),
                          tooltip: phoneEditorTab == 1 ? 'Edit' : 'Preview',
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            setState(() => phoneEditorTab = phoneEditorTab == 0 ? 1 : 0);
                          },
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.more_horiz, color: Colors.grey[400], size: 20),
                        tooltip: 'Details',
                        onPressed: () => _showPhoneInspectorSheet(line),
                      ),
                    ],
                    bottom: PreferredSize(
                      preferredSize: const Size.fromHeight(1),
                      child: Container(height: 1, color: line),
                    ),
                  )
                : AppBar(
                    backgroundColor: paper,
                    surfaceTintColor: Colors.transparent,
                    elevation: 0,
                    titleSpacing: 12,
                    title: Row(children: [
                      Hero(
                        tag: 'logo',
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFF8B7FF5), Color(0xFF6C5CE7)]),
                              borderRadius: BorderRadius.circular(8)),
                          child: const Center(child: Text('◈', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700))),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text('Second Brain', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
                      const Spacer(),
                      if (selectedTab == AppTab.notes)
                        IconButton(
                          icon: Icon(Icons.search, color: searchFocused ? const Color(0xFF8B7FF5) : Colors.grey[400]),
                          tooltip: 'Search',
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            setState(() => searchFocused = !searchFocused);
                            if (searchFocused) searchFocus.requestFocus();
                          },
                        ),
                      IconButton(
                        icon: Icon(Icons.settings_outlined, color: Colors.grey[400], size: 20),
                        tooltip: 'Settings',
                        onPressed: _showSettings,
                      ),
                    ]),
                    bottom: PreferredSize(
                      preferredSize: const Size.fromHeight(1),
                      child: Container(height: 1, color: line),
                    ),
                  ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: _isLoading
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFF8B7FF5))),
                    const SizedBox(height: 14),
                    Text('Loading vault…', style: GoogleFonts.inter(color: Colors.grey[500], fontSize: 13)),
                    Text(widget.vault.path, style: GoogleFonts.jetBrainsMono(color: Colors.grey[600], fontSize: 11)),
                  ]))
              : _loadError != null
                  ? Center(
                      child: Container(
                      margin: const EdgeInsets.all(20),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(color: const Color(0xFF1E1D26), borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.error_outline, color: Colors.redAccent),
                        const SizedBox(height: 10),
                        Text('Failed to load vault', style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        Text(_loadError!, style: GoogleFonts.jetBrainsMono(color: Colors.grey[500], fontSize: 11)),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _load, style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B7FF5)), child: const Text('Retry')),
                      ]),
                    ))
                  : _phoneBodyForTab(line, showDetail),
        ),
        bottomNavigationBar: SafeArea(
          child: NavigationBar(
            backgroundColor: const Color(0xFF0E0D12),
            indicatorColor: const Color(0xFF8B7FF5).withValues(alpha: 0.18),
            surfaceTintColor: Colors.transparent,
            height: 64 + (bottomPad > 0 ? 0 : 0),
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            selectedIndex: selectedTab == AppTab.notes ? 0 : selectedTab == AppTab.map ? 1 : 2,
            onDestinationSelected: (i) {
              HapticFeedback.selectionClick();
              if (isDirty && active != null) _save(silent: true);
              setState(() {
                if (i == 0) selectedTab = AppTab.notes;
                if (i == 1) selectedTab = AppTab.map;
                if (i == 2) selectedTab = AppTab.files;
                if (i != 0) active = null;
              });
            },
            destinations: [
              const NavigationDestination(icon: Icon(Icons.article_outlined), selectedIcon: Icon(Icons.article), label: 'Notes'),
              const NavigationDestination(icon: Icon(Icons.hub_outlined), selectedIcon: Icon(Icons.hub), label: 'Map'),
              NavigationDestination(
                  icon: Badge(isLabelVisible: orphans.isNotEmpty, label: Text('${orphans.length}'), child: const Icon(Icons.folder_outlined)),
                  selectedIcon: Badge(isLabelVisible: orphans.isNotEmpty, label: Text('${orphans.length}'), child: const Icon(Icons.folder)),
                  label: 'Files'),
            ],
          ),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.endContained,
        floatingActionButton: selectedTab == AppTab.notes && !showDetail
            ? SafeArea(
                child: Padding(
                  padding: EdgeInsets.only(bottom: bottomPad > 0 ? 8 : 0),
                  child: FloatingActionButton.extended(
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      _showCapture();
                    },
                    backgroundColor: const Color(0xFF8B7FF5),
                    foregroundColor: Colors.white,
                    elevation: 6,
                    icon: const Icon(Icons.add, size: 18),
                    label: Text('Create', style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 13)),
                    tooltip: 'Capture — Typed · Photo · PDF · S Pen',
                  ),
                ),
              )
            : selectedTab == AppTab.notes && showDetail
                ? FloatingActionButton.small(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      setState(() => phoneEditorTab = phoneEditorTab == 0 ? 1 : 0);
                    },
                    backgroundColor: const Color(0xFF1E1D26),
                    foregroundColor: Colors.white,
                    tooltip: phoneEditorTab == 0 ? 'Preview' : 'Edit',
                    child: Icon(phoneEditorTab == 0 ? Icons.visibility : Icons.edit, size: 18),
                  )
                : null,
      ),
    );
  }

  // ── Tablet scaffold — Samsung Galaxy Tab S6 Lite / S8: rail + list + detail ──
  Widget _buildTabletScaffold(BuildContext context, Color paper, Color bg, Color line, {required bool isPortrait}) {
    final isNotes = selectedTab == AppTab.notes;
    // Tablet: master-detail. Never show phone stack; keep list + editor side-by-side in landscape
    if (isNotes && isPortrait) {
      // Portrait tablet = phone-like but with wider floating capture + larger hit targets
      return _buildPhoneScaffold(context, paper, bg, line);
    }
    // Landscape tablet / large: rail + list + paper
    final listFlex = Container(
      width: 360,
      decoration: BoxDecoration(color: bg, border: Border(right: BorderSide(color: line))),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Row(children: [
            Text('Notes', style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 13, color: Colors.white)),
            const SizedBox(width: 8),
            Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: const Color(0xFF1E1D26), borderRadius: BorderRadius.circular(8), border: Border.all(color: line)),
                child: Text('${filtered.length}', style: GoogleFonts.jetBrainsMono(fontSize: 10, color: Colors.grey[400]))),
            const Spacer(),
            IconButton(
                icon: const Icon(Icons.add, size: 18, color: Colors.white),
                tooltip: 'New note',
                style: IconButton.styleFrom(backgroundColor: const Color(0xFF8B7FF5), foregroundColor: Colors.white, minimumSize: const Size(32, 32)),
                onPressed: _createTyped),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1D26),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: searchFocused ? const Color(0xFF8B7FF5) : line, width: searchFocused ? 1.2 : 1),
            ),
            child: TextField(
              controller: searchCtrl,
              focusNode: searchFocus,
              onChanged: (v) => setState(() => query = v),
              style: GoogleFonts.inter(fontSize: 13, color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search notes, tags, OCR…',
                hintStyle: GoogleFonts.inter(fontSize: 13, color: Colors.grey[500]),
                prefixIcon: Icon(Icons.search, size: 18, color: searchFocused ? const Color(0xFF8B7FF5) : Colors.grey[600]),
                suffixIcon: query.isNotEmpty
                    ? IconButton(icon: Icon(Icons.clear, size: 16, color: Colors.grey[500]), onPressed: () { searchCtrl.clear(); setState(() => query = ''); })
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
                isDense: true,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _pill('All', activeFilter == 'all', () => setState(() => activeFilter = 'all')),
                const SizedBox(width: 6),
                _pill('Handwritten', activeFilter == 'handwritten', () => setState(() => activeFilter = 'handwritten')),
                const SizedBox(width: 6),
                _pill('#physics', activeFilter == 'physics', () => setState(() => activeFilter = 'physics')),
              ])),
        ),
        const SizedBox(height: 10),
        Divider(height: 1, color: line),
        Expanded(
          child: filtered.isEmpty
              ? Center(child: Text(query.isEmpty ? 'No notes yet' : 'No matches for "$query"', style: GoogleFonts.inter(color: Colors.grey[600], fontSize: 12)))
              : GroupedList(notes: filtered, activeId: active?.id, onOpen: _open),
        ),
      ]),
    );

    final detailFlex = Expanded(
      child: selectedTab == AppTab.map
          ? _buildMapTab(line)
          : selectedTab == AppTab.files
              ? _buildFilesTab(line)
              : active == null
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.article_outlined, size: 40, color: Colors.grey[800]),
                      const SizedBox(height: 12),
                      Text('Select a note', style: GoogleFonts.inter(color: Colors.grey[600], fontSize: 14, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Text('Choose from list or create with ＋', style: GoogleFonts.inter(color: Colors.grey[700], fontSize: 12)),
                    ]))
                  : _tabletEditor(line),
    );

    return Scaffold(
      backgroundColor: paper,
      body: Row(children: [
        // Rail — Samsung Notes style: compact icons, S Pen entry, sync dot
        Container(
          width: 72,
          decoration: BoxDecoration(color: const Color(0xFF0E0D12), border: Border(right: BorderSide(color: line))),
          child: SafeArea(
            child: Column(children: [
              const SizedBox(height: 10),
              Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF8B7FF5), Color(0xFF6C5CE7)]),
                      borderRadius: BorderRadius.circular(10)),
                  child: const Center(child: Text('◈', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)))),
              const SizedBox(height: 18),
              _railBtn(Icons.article_outlined, 'Notes', selectedTab == AppTab.notes, () => setState(() => selectedTab = AppTab.notes)),
              _railBtn(Icons.hub, 'Map', selectedTab == AppTab.map, _openMap),
              _railBtn(Icons.folder_outlined, 'Files', selectedTab == AppTab.files, _openFiles,
                  badge: orphans.isNotEmpty ? '${orphans.length}' : null, badgeColor: Colors.amber.shade700),
              _railBtn(Icons.draw, 'S Pen', false, _createHandwritten),
              const Spacer(),
              IconButton(icon: Icon(Icons.settings, size: 18, color: syncEnabled ? const Color(0xFF6BCB77) : Colors.grey[500]), tooltip: 'Settings', onPressed: _showSettings),
              const SizedBox(height: 8),
              Container(width: 8, height: 8, decoration: BoxDecoration(color: syncEnabled ? const Color(0xFF6BCB77) : Colors.grey[700], shape: BoxShape.circle)),
              const SizedBox(height: 12),
            ]),
          ),
        ),
        if (selectedTab == AppTab.notes) listFlex,
        detailFlex,
      ]),
      floatingActionButton: selectedTab == AppTab.notes
          ? FloatingActionButton.extended(
              onPressed: () {
                HapticFeedback.mediumImpact();
                _showCapture();
              },
              backgroundColor: const Color(0xFF8B7FF5),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add, size: 18),
              label: Text('Create', style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 13)),
            )
          : null,
    );
  }

  Widget _tabletEditor(Color line) {
    // Reuse desktop-style centered paper but with tablet-safe padding and larger hit targets
    final a = active!;
    return Column(children: [
      Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(color: const Color(0xFF0E0D12), border: Border(bottom: BorderSide(color: line))),
        child: Row(children: [
          Expanded(child: Text(a.path, style: GoogleFonts.jetBrainsMono(fontSize: 11, color: Colors.grey[500]), overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 12),
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: const Color(0xFF1E1D26), borderRadius: BorderRadius.circular(20), border: Border.all(color: isDirty ? Colors.amber.shade800 : line)),
              child: Row(children: [
                Container(width: 6, height: 6, decoration: BoxDecoration(color: isSaving ? Colors.amber : (isDirty ? Colors.amber.shade400 : const Color(0xFF6BCB77)), shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text(isSaving ? 'Saving…' : (isDirty ? 'Unsaved' : 'Saved'), style: GoogleFonts.inter(fontSize: 11, color: Colors.grey[300])),
              ])),
          const SizedBox(width: 12),
          SegmentedButton<bool>(
            segments: const [ButtonSegment(value: false, label: Text('Edit')), ButtonSegment(value: true, label: Text('Preview'))],
            selected: {preview},
            onSelectionChanged: (s) => setState(() => preview = s.first),
            style: ButtonStyle(visualDensity: VisualDensity.compact),
          ),
          const SizedBox(width: 8),
          FilledButton(onPressed: isSaving ? null : () => _save(), style: FilledButton.styleFrom(backgroundColor: isDirty ? const Color(0xFF8B7FF5) : const Color(0xFF2A2835)), child: Text(isSaving ? 'Saving…' : 'Save', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600))),
        ]),
      ),
      Expanded(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                TextField(controller: titleCtrl, style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white), decoration: InputDecoration(border: InputBorder.none, hintText: 'Title', hintStyle: GoogleFonts.inter(color: Colors.grey[700]), isDense: true), maxLines: null),
                const SizedBox(height: 8),
                if (!preview)
                  CompositedTransformTarget(
                    link: _autocompleteLink,
                    child: TextField(
                        controller: bodyCtrl,
                        focusNode: bodyFocus,
                        maxLines: null,
                        style: GoogleFonts.jetBrainsMono(fontSize: 14, height: 1.75, color: Colors.grey[200]),
                        decoration: InputDecoration(border: InputBorder.none, hintText: r'Write markdown… [[wikilink]] #tag  •  $a^2$ for math', hintStyle: GoogleFonts.jetBrainsMono(color: Colors.grey[700], fontSize: 13))),
                  )
                else
                  _MathPreview(text: bodyCtrl.text, vaultPath: widget.vault.path),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _phoneBodyForTab(Color line, bool showDetail) {
    if (selectedTab == AppTab.map) {
      return GraphPage(
        notes: notes,
        showHeader: false,
        onSelect: (id) {
          final found = notes.where((n) => n.id == id).toList();
          if (found.isNotEmpty) {
            setState(() {
              selectedTab = AppTab.notes;
              active = found.first;
              titleCtrl.text = active!.title;
              bodyCtrl.text = active!.body;
              phoneEditorTab = 0;
            });
          }
        },
      );
    }
    if (selectedTab == AppTab.files) {
      return _buildFilesTab(line);
    }
    // notes tab
    if (showDetail) return _phoneEditor(line);
    return _phoneNotesList(line);
  }

  Widget _phoneNotesList(Color line) {
    // Samsung Notes: pull-to-refresh, large 48dp touch, haptics, keyboard-aware search
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1D26),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: searchFocused ? const Color(0xFF8B7FF5) : line, width: searchFocused ? 1.2 : 1),
            boxShadow: searchFocused ? [BoxShadow(color: const Color(0xFF8B7FF5).withValues(alpha: 0.12), blurRadius: 12)] : null,
          ),
          child: TextField(
            controller: searchCtrl,
            focusNode: searchFocus,
            onChanged: (v) => setState(() => query = v),
            textInputAction: TextInputAction.search,
            style: GoogleFonts.inter(fontSize: 14, color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Search notes, tags, OCR…',
              hintStyle: GoogleFonts.inter(fontSize: 13, color: Colors.grey[500]),
              prefixIcon: Icon(Icons.search, size: 18, color: searchFocused ? const Color(0xFF8B7FF5) : Colors.grey[600]),
              suffixIcon: query.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.clear, size: 16, color: Colors.grey[500]),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        searchCtrl.clear();
                        setState(() => query = '');
                      })
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
              isDense: true,
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(children: [
            _pill('All', activeFilter == 'all', () {
              HapticFeedback.selectionClick();
              setState(() => activeFilter = 'all');
            }),
            const SizedBox(width: 8),
            _pill('Handwritten', activeFilter == 'handwritten', () {
              HapticFeedback.selectionClick();
              setState(() => activeFilter = 'handwritten');
            }),
            const SizedBox(width: 8),
            _pill('#physics', activeFilter == 'physics', () {
              HapticFeedback.selectionClick();
              setState(() => activeFilter = 'physics');
            }),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      Divider(height: 1, color: line),
      Expanded(
        child: RefreshIndicator(
          color: const Color(0xFF8B7FF5),
          backgroundColor: const Color(0xFF1E1D26),
          onRefresh: () async {
            HapticFeedback.mediumImpact();
            await _load();
            await _loadAssets();
          },
          child: filtered.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.note_outlined, color: Colors.grey[700], size: 36),
                        const SizedBox(height: 12),
                        Text(query.isEmpty ? 'No notes yet' : 'No matches for "$query"', style: GoogleFonts.inter(color: Colors.grey[600], fontSize: 13), textAlign: TextAlign.center),
                        const SizedBox(height: 8),
                        if (query.isNotEmpty)
                          Text('Try different keywords or check OCR', style: GoogleFonts.inter(color: Colors.grey[700], fontSize: 11)),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                            onPressed: () {
                              HapticFeedback.mediumImpact();
                              _createTyped();
                            },
                            icon: const Icon(Icons.add, size: 16),
                            label: Text(query.isEmpty ? 'New note' : 'Clear search', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B7FF5), minimumSize: const Size(0, 44))),
                      ]),
                    ),
                  ],
                )
              : GroupedList(notes: filtered, activeId: active?.id, onOpen: (n) {
                  HapticFeedback.selectionClick();
                  setState(() {
                    active = n;
                    titleCtrl.text = n.title;
                    bodyCtrl.text = n.body;
                    phoneEditorTab = 0;
                    preview = false;
                    isDirty = false;
                  });
                }),
        ),
      ),
    ]);
  }

  Widget _phoneEditor(Color line) {
    final a = active!;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final keyboardVisible = bottomInset > 80;
    return Column(children: [
      // compact dirty bar — 22dp, not 32, so writing area not hidden
      if (isDirty || isSaving)
        Container(
          height: 22,
          color: isSaving ? const Color(0xFF1A2E1F) : const Color(0xFF2A2410),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(children: [
            SizedBox(
              width: 10,
              height: 10,
              child: isSaving
                  ? const CircularProgressIndicator(strokeWidth: 1.4, color: Color(0xFF6BCB77))
                  : Container(width: 6, height: 6, decoration: const BoxDecoration(color: Colors.amber, shape: BoxShape.circle)),
            ),
            const SizedBox(width: 6),
            Text(isSaving ? 'Saving…' : 'Unsaved',
                style: GoogleFonts.jetBrainsMono(fontSize: 10, color: isSaving ? const Color(0xFF6BCB77) : Colors.amber[200])),
            const Spacer(),
            InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                _save();
              },
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text('Save', style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
            ),
          ]),
        ),
      // title — compact 18pt, 8+4 padding (was 20pt / 14+6) to reclaim  ~18px
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: TextField(
          controller: titleCtrl,
          textInputAction: TextInputAction.next,
          style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2),
          decoration: InputDecoration(
            hintText: 'Untitled',
            hintStyle: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.grey[700]),
            border: InputBorder.none,
            isDense: true,
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ),
      // path/tags row — hidden when keyboard visible to give writing space (Samsung Notes behavior)
      if (!keyboardVisible)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(color: const Color(0xFF252433), borderRadius: BorderRadius.circular(20), border: Border.all(color: line)),
                child: Text(a.path, style: GoogleFonts.jetBrainsMono(fontSize: 9, color: Colors.grey[500]), overflow: TextOverflow.ellipsis),
              ),
            ),
            const SizedBox(width: 6),
            Text('${a.tags.length} tags', style: GoogleFonts.inter(fontSize: 10, color: Colors.grey[600])),
            const Spacer(),
            IconButton(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  _createHandwritten();
                },
                icon: const Icon(Icons.draw, size: 14, color: Color(0xFFE8B84A)),
                tooltip: 'Open S Pen',
                style: IconButton.styleFrom(backgroundColor: const Color(0xFF1E1D26), side: BorderSide(color: const Color(0xFFE8B84A).withValues(alpha: 0.4)), minimumSize: const Size(28, 28), tapTargetSize: MaterialTapTargetSize.shrinkWrap)),
          ]),
        ),
      SizedBox(height: keyboardVisible ? 6 : 8),
      // segmented Edit / Preview — compact 36dp, visualDensity compact
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SizedBox(
          width: double.infinity,
          height: 36,
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Edit', style: TextStyle(fontSize: 12)), icon: Icon(Icons.edit_outlined, size: 14)),
              ButtonSegment(value: 1, label: Text('Preview', style: TextStyle(fontSize: 12)), icon: Icon(Icons.visibility_outlined, size: 14)),
            ],
            selected: {phoneEditorTab},
            onSelectionChanged: (s) {
              HapticFeedback.selectionClick();
              setState(() => phoneEditorTab = s.first);
            },
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? const Color(0xFF8B7FF5) : const Color(0xFF1E1D26)),
              foregroundColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? Colors.white : Colors.grey[400]),
              side: WidgetStateProperty.all(BorderSide(color: line)),
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Divider(height: 1, color: line),
      Expanded(
        child: phoneEditorTab == 1
            ? SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, 16, 16, 100 + bottomInset),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (a.isHandwritten)
                    _HandwrittenCard(vault: widget.vault, note: a, ocrService: ocrService, ocrQueue: ocrQueue, onUpdate: _load)
                        .animate()
                        .fadeIn(delay: 180.ms)
                        .slideY(begin: 0.04, end: 0),
                  if (a.isHandwritten) const SizedBox(height: 22),
                  _MathPreview(text: bodyCtrl.text, vaultPath: widget.vault.path),
                  const SizedBox(height: 30),
                  Divider(color: line),
                  const SizedBox(height: 14),
                  Text('CONNECTIONS', style: GoogleFonts.inter(fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w700, color: Colors.grey[500])),
                  const SizedBox(height: 10),
                  ..._backlinks().map((b) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _open(b);
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: const Color(0xFF1A1820), borderRadius: BorderRadius.circular(10), border: Border.all(color: line)),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(b.title, style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
                              const SizedBox(height: 2),
                              Text(b.body.replaceAll('\n', ' ').take(80), style: GoogleFonts.inter(fontSize: 11, color: Colors.grey[500]), maxLines: 1, overflow: TextOverflow.ellipsis),
                            ]),
                          ),
                        ),
                      )),
                  if (_backlinks().isEmpty) Text('No backlinks yet — type [[ to connect', style: GoogleFonts.inter(fontSize: 11, color: Colors.grey[600])),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _showPhoneInspectorSheet(line),
                      icon: const Icon(Icons.info_outline, size: 16),
                      label: Text('Show details', style: GoogleFonts.inter(fontSize: 12)),
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: line), minimumSize: const Size(0, 44)),
                    ),
                  ),
                  SizedBox(height: bottomInset),
                ]),
              )
            : Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, bottomInset > 0 ? bottomInset : 8),
                child: CompositedTransformTarget(
                  link: _autocompleteLink,
                  child: KeyboardListener(
                    focusNode: FocusNode(),
                    onKeyEvent: (e) {
                      if (_handleAutocompleteKey(e)) {}
                    },
                    child: TextField(
                      controller: bodyCtrl,
                      focusNode: bodyFocus,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      style: GoogleFonts.jetBrainsMono(fontSize: 13.5, height: 1.7, color: Colors.grey[200]),
                      decoration: InputDecoration(
                        hintText: 'Start writing… Use [[wikilink]] and #tags — connected to graph',
                        hintStyle: GoogleFonts.jetBrainsMono(fontSize: 13, height: 1.7, color: Colors.grey[700]),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    ]);
  }

  void _showPhoneInspectorSheet(Color line) {
    final a = active;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (_, ctrl) => Container(
          decoration: BoxDecoration(color: const Color(0xFF1E1D26), borderRadius: const BorderRadius.vertical(top: Radius.circular(20)), border: Border.all(color: line)),
          child: ListView(controller: ctrl, padding: const EdgeInsets.all(16), children: [
            Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: Colors.grey[700], borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 12),
            if (a == null)
              Column(children: [
                Icon(Icons.insights, color: Colors.grey[700], size: 28),
                const SizedBox(height: 8),
                Text('No selection', style: GoogleFonts.inter(color: Colors.grey[500], fontSize: 12)),
                Text('${notes.length} notes · ${assets.length} assets', style: GoogleFonts.jetBrainsMono(color: Colors.grey[600], fontSize: 11)),
              ])
            else ...[
              Text(a.title, style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
              const SizedBox(height: 4),
              Text(a.path, style: GoogleFonts.jetBrainsMono(fontSize: 10, color: Colors.grey[500])),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: a.tags
                    .map((t) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: const Color(0xFF252433), borderRadius: BorderRadius.circular(20), border: Border.all(color: line)),
                          child: Text('#$t', style: GoogleFonts.jetBrainsMono(fontSize: 10, color: Colors.white)),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 14),
              Divider(color: line),
              const SizedBox(height: 8),
              Text('CONNECTIONS', style: GoogleFonts.inter(fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.w700, color: Colors.grey[500])),
              const SizedBox(height: 8),
              if (a.links.isEmpty) Text('No outgoing links — type [[', style: GoogleFonts.inter(fontSize: 11, color: Colors.grey[600])),
              ...a.links.map((l) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(context);
                        final t = notes.where((n) => n.title.toLowerCase().contains(l.toLowerCase())).toList();
                        if (t.isNotEmpty) _open(t.first);
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(color: const Color(0xFF0E0D12), borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFF8B7FF5).withValues(alpha: 0.3))),
                        child: Row(children: [
                          const Icon(Icons.link, size: 12, color: Color(0xFF8B7FF5)),
                          const SizedBox(width: 6),
                          Expanded(child: Text(l, style: GoogleFonts.inter(fontSize: 11, color: Colors.white), overflow: TextOverflow.ellipsis)),
                        ]),
                      ),
                    ),
                  )),
              const SizedBox(height: 10),
              Text('BACKLINKS · ${_backlinks().length}', style: GoogleFonts.inter(fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.w700, color: Colors.grey[500])),
              const SizedBox(height: 8),
              if (_backlinks().isEmpty) Text('No backlinks yet', style: GoogleFonts.inter(fontSize: 11, color: Colors.grey[600])),
              ..._backlinks().map((b) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(context);
                        _open(b);
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: const Color(0xFF1A1820), borderRadius: BorderRadius.circular(8), border: Border.all(color: line)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(b.title, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
                          Text(b.body.replaceAll('\n', ' ').take(60), style: GoogleFonts.inter(fontSize: 10, color: Colors.grey[500]), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ]),
                      ),
                    ),
                  )),
              const SizedBox(height: 100),
            ],
          ]),
        ),
      ),
    );
  }

}

class _HandwrittenCard extends StatefulWidget {
  final Vault vault;
  final VaultNote note;
  final OcrService? ocrService;
  final OcrQueue? ocrQueue;
  final Future<void> Function() onUpdate;
  const _HandwrittenCard(
      {required this.vault,
      required this.note,
      required this.ocrService,
      this.ocrQueue,
      required this.onUpdate});

  @override
  State<_HandwrittenCard> createState() => _HandwrittenCardState();
}

class _HandwrittenCardState extends State<_HandwrittenCard> {
  bool collapsed = false;
  OcrSidecar? sidecar;
  bool running = false;

  List<String> get assetRels {
    final src = widget.note.frontmatter['source'];
    if (src is Map && src['assetRefs'] is List && (src['assetRefs'] as List).isNotEmpty) {
      return List<String>.from((src['assetRefs'] as List).map((e) => e.toString()));
    }
    final m = RegExp(r'assets\/[^\s\)\"\]]+').firstMatch(widget.note.raw);
    if (m != null) return [m.group(0)!];
    return [];
  }

  String get assetRel => assetRels.isNotEmpty ? assetRels.first : '';

  @override
  void initState() {
    super.initState();
    _loadSidecar();
  }

  @override
  void didUpdateWidget(covariant _HandwrittenCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.note.raw != widget.note.raw || oldWidget.note.frontmatter['source'] != widget.note.frontmatter['source']) {
      _loadSidecar();
    }
  }

  Future<void> _loadSidecar() async {
    if (assetRel.isEmpty) return;
    final sc = await widget.vault.readOcrSidecar(assetRel);
    if (mounted) setState(() => sidecar = sc);
  }

  Future<void> _runOcr() async {
    if (assetRel.isEmpty) return;
    final file = File(p.join(widget.vault.path, assetRel));
    if (!await file.exists()) return;
    setState(() => running = true);
    try {
      final svc = widget.ocrService ?? NoopOcr();
      if (widget.ocrQueue != null) {
        widget.ocrQueue!.enqueue(assetRel, widget.note.path);
        // Optimistically set processing
        await widget.vault.updateNoteOcrStatus(widget.note, assetRel, OcrStatus.processing);
        await _loadSidecar();
        await widget.onUpdate();
      } else {
        final ocr = await svc.recognize(file);
        final status = ocr.isEmpty ? OcrStatus.failed : OcrStatus.transcribed;
        final sc = OcrSidecar(
          assetRel: assetRel,
          model: ocr.model,
          confidence: ocr.confidence,
          text: ocr.text,
          boxes: ocr.boxes,
          status: status,
          created: DateTime.now().toUtc().toIso8601String(),
          error: ocr.isEmpty ? 'empty' : null,
        );
        await widget.vault.writeOcrSidecar(sc);
        await widget.vault.updateNoteOcrStatus(widget.note, assetRel, status, model: ocr.model, confidence: ocr.confidence);
        setState(() => sidecar = sc);
        await widget.onUpdate();
      }
    } finally {
      if (mounted) setState(() => running = false);
      await _loadSidecar();
    }
  }

  Future<void> _accept() async {
    final text = sidecar?.text.trim() ?? '';
    if (text.isEmpty) return;
    final clean = text.replaceAll('\n', '\n');
    final addition = '\n\n## Transcription\n\n$clean\n';
    // Avoid duplicating if already verified
    if (widget.note.body.contains('## Transcription') && widget.note.body.contains(text.substring(0, (text.length > 20 ? 20 : text.length)))) {
      return;
    }
    await widget.vault.updateNote(widget.note, newBody: widget.note.body + addition, newSource: {
      ...Map<String, dynamic>.from(widget.note.frontmatter['source'] as Map? ?? {}),
      'ocrStatus': OcrStatus.verified,
    });
    // Update sidecar status to verified
    if (sidecar != null) {
      await widget.vault.writeOcrSidecar(sidecar!.copyWith(status: OcrStatus.verified));
    }
    await widget.vault.updateNoteOcrStatus(widget.note, assetRel, OcrStatus.verified);
    await widget.onUpdate();
  }

  @override
  Widget build(BuildContext context) {
    if (assetRel.isEmpty) return const SizedBox();
    final file = File(p.join(widget.vault.path, assetRel));
    final status = sidecar?.status ?? widget.note.ocrStatus;
    final conf = sidecar?.confidence ?? 0;
    final hasText = sidecar != null && sidecar!.text.trim().isNotEmpty;
    final statusColor = switch (status) {
      OcrStatus.transcribed => const Color(0xFF6BCB77),
      OcrStatus.verified => const Color(0xFF6BCB77),
      OcrStatus.processing => const Color(0xFFE8C547),
      OcrStatus.failed => Colors.redAccent,
      _ => Colors.grey[500]!,
    };
    final statusLabel = switch (status) {
      OcrStatus.pending => 'pending',
      OcrStatus.processing => 'processing',
      OcrStatus.transcribed => 'transcribed',
      OcrStatus.verified => 'verified',
      OcrStatus.failed => 'failed',
      _ => status,
    };
    return Container(
      decoration: BoxDecoration(
          color: const Color(0xFF1A1820),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF2A2835))),
      child: Column(children: [
        InkWell(
          onTap: () => setState(() => collapsed = !collapsed),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                      color: const Color(0xFF8B7FF5).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.image, size: 14, color: Color(0xFF8B7FF5))),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(assetRel.split('/').last,
                    style: GoogleFonts.jetBrainsMono(
                        fontSize: 12, fontWeight: FontWeight.w500, color: Colors.white),
                    overflow: TextOverflow.ellipsis),
                if (assetRels.length > 1)
                  Text('+${assetRels.length - 1} more image${assetRels.length > 2 ? 's' : ''}',
                      style: GoogleFonts.inter(fontSize: 10, color: Colors.grey[500])),
              ])),
              const SizedBox(width: 8),
              Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: statusColor.withValues(alpha: 0.30))),
                  child: Text(statusLabel,
                      style: GoogleFonts.inter(fontSize: 11, color: statusColor, fontWeight: FontWeight.w600))),
              const SizedBox(width: 6),
              Container(
                  decoration: BoxDecoration(
                      color: hasText ? const Color(0xFF1A2E1F) : const Color(0xFF252433),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: hasText ? const Color(0xFF2A4A2E) : const Color(0xFF2A2835))),
                  child: Text(
                      hasText ? 'OCR ${(conf * 100).toStringAsFixed(0)}%' : (status == OcrStatus.processing ? 'OCR …' : 'OCR —'),
                      style: GoogleFonts.inter(
                          fontSize: 11, fontWeight: FontWeight.w600, color: hasText ? const Color(0xFF6BCB77) : Colors.grey[400]))),
              const SizedBox(width: 6),
              AnimatedRotation(
                  duration: const Duration(milliseconds: 200),
                  turns: collapsed ? 0.5 : 0,
                  child: Icon(Icons.expand_less, size: 18, color: Colors.grey[500])),
            ]),
          ),
        ),
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 260),
          crossFadeState: collapsed ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          secondChild: const SizedBox(width: double.infinity),
          firstChild: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: file.existsSync()
                    ? Image.file(file,
                        width: 160,
                        height: 100,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                            width: 160,
                            height: 100,
                            decoration: BoxDecoration(
                                color: const Color(0xFF252433), borderRadius: BorderRadius.circular(10)),
                            child: const Icon(Icons.broken_image, color: Colors.grey)))
                    : Container(
                        width: 160,
                        height: 100,
                        decoration: BoxDecoration(
                            color: const Color(0xFF252433), borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.image_outlined, color: Colors.grey)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(status == OcrStatus.verified ? 'TRANSCRIPTION · VERIFIED' : 'OCR DRAFT · ${(statusLabel).toUpperCase()}',
                      style: GoogleFonts.inter(
                          fontSize: 10, letterSpacing: 0.9, fontWeight: FontWeight.w700, color: Colors.grey[500])),
                  const SizedBox(height: 8),
                  if (running || status == OcrStatus.processing)
                    Row(children: [
                      SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.grey[500])),
                      const SizedBox(width: 8),
                      Text('Transcribing in background…', style: GoogleFonts.jetBrainsMono(fontSize: 11, color: Colors.grey[400])),
                    ])
                  else if (hasText)
                    SelectableText(sidecar!.text,
                        style: GoogleFonts.jetBrainsMono(fontSize: 11, height: 1.65, color: Colors.grey[300]))
                  else if (status == OcrStatus.failed)
                    Text(sidecar?.error ?? 'OCR failed — no text extracted. Try Re-run with a clearer crop.',
                        style: GoogleFonts.inter(fontSize: 11, height: 1.5, color: Colors.red[300]))
                  else
                    Text('No transcription yet — image preserved and mappable via tags/links. OCR will run in background and make this searchable.',
                        style: GoogleFonts.inter(fontSize: 11, height: 1.5, color: Colors.grey[500])),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    FilledButton(
                        onPressed: running ? null : _runOcr,
                        style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF8B7FF5),
                            minimumSize: const Size(88, 30),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                        child: Text(running ? 'Running…' : 'Re-run OCR',
                            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600))),
                    if (hasText)
                      OutlinedButton(
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: sidecar!.text));
                            if (context.mounted)
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                  content: Text('Copied OCR', style: GoogleFonts.inter()),
                                  backgroundColor: const Color(0xFF1E1D26),
                                  behavior: SnackBarBehavior.floating));
                          },
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size(80, 30),
                              side: const BorderSide(color: Color(0xFF2A2835)),
                              foregroundColor: Colors.white),
                          child: Text('Copy', style: GoogleFonts.inter(fontSize: 11))),
                    if (hasText && status != OcrStatus.verified)
                      FilledButton(
                          onPressed: _accept,
                          style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF1A2E1F),
                              minimumSize: const Size(88, 30),
                              side: const BorderSide(color: Color(0xFF2A4A2E)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                          child: Text('Accept',
                              style: GoogleFonts.inter(
                                  fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF6BCB77)))),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final res = await Navigator.push<VaultNote?>(
                          context,
                          MaterialPageRoute(builder: (_) => HandwrittenNotePage(vault: widget.vault, ocrService: widget.ocrService, ocrQueue: widget.ocrQueue, existing: widget.note)),
                        );
                        await widget.onUpdate();
                        if (res != null && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ink saved', style: GoogleFonts.inter()), backgroundColor: const Color(0xFF1A2E1F)));
                        }
                      },
                      icon: const Icon(Icons.draw, size: 14, color: Color(0xFFE8B84A)),
                      label: Text('S Pen', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFE8B84A))),
                      style: OutlinedButton.styleFrom(minimumSize: Size(88, 30), side: BorderSide(color: Color(0xFFE8B84A)), foregroundColor: Color(0xFFE8B84A)),
                    ),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _MathPreview extends StatelessWidget {
  final String text;
  final String vaultPath;
  const _MathPreview({super.key, required this.text, required this.vaultPath});

  @override
  Widget build(BuildContext context) {
    // Resolve inline asset images for preview: replace ![[assets/...]] and ![...](assets/...)
    final normalized = text;
    final parts = <Widget>[];
    final lines = normalized.split('\n');
    for (final line in lines) {
      final assetMatch =
          RegExp(r'!\[\[\s*(assets\/[^\]]+)\s*\]\]').firstMatch(line);
      final mdImgMatch =
          RegExp(r'!\[.*?\]\((assets\/[^\)]+)\)').firstMatch(line);
      final rel = assetMatch?.group(1) ?? mdImgMatch?.group(1);
      if (rel != null) {
        final f = File(p.join(vaultPath, rel));
        if (f.existsSync() &&
            ['.jpg', '.jpeg', '.png', '.webp', '.gif']
                .any((e) => rel.toLowerCase().endsWith(e))) {
          parts.add(Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.file(f,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                          height: 80,
                          color: const Color(0xFF252433),
                          child: const Icon(Icons.broken_image,
                              color: Colors.grey))))));
          continue;
        }
      }
      if (line.trim().startsWith(r'$$') || line.contains(r'$')) {
        final segs = _splitMath(line);
        if (segs.length == 1 && segs.first.isMath) {
          parts.add(Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Math.tex(segs.first.text,
                      textStyle: GoogleFonts.jetBrainsMono(
                          fontSize: 14, color: Colors.grey[200])))
              .animate()
              .fadeIn());
        } else if (segs.any((s) => s.isMath)) {
          parts.add(Wrap(
                  children: segs
                      .map((s) => s.isMath
                          ? Math.tex(s.text,
                              textStyle: GoogleFonts.jetBrainsMono(
                                  fontSize: 13, color: Colors.grey[200]))
                          : Text(s.text,
                              style: GoogleFonts.inter(
                                  fontSize: 13,
                                  height: 1.6,
                                  color: Colors.grey[300])))
                      .toList())
              .animate()
              .fadeIn());
        } else {
          parts.add(MarkdownBody(
              data: line,
              styleSheet: MarkdownStyleSheet(
                  p: GoogleFonts.inter(
                      fontSize: 13, height: 1.6, color: Colors.grey[300]))));
        }
      } else {
        parts.add(MarkdownBody(
            data: line,
            styleSheet: MarkdownStyleSheet(
                p: GoogleFonts.inter(
                    fontSize: 13, height: 1.6, color: Colors.grey[300]))));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: parts)
        .animate()
        .fadeIn(duration: 260.ms);
  }

  List<_Seg> _splitMath(String s) {
    final out = <_Seg>[];
    final reg = RegExp(r'\$\$?([^$]+)\$\$?');
    int last = 0;
    for (final m in reg.allMatches(s)) {
      if (m.start > last) out.add(_Seg(s.substring(last, m.start), false));
      out.add(_Seg(m.group(1)!, true));
      last = m.end;
    }
    if (last < s.length) out.add(_Seg(s.substring(last), false));
    if (out.isEmpty) out.add(_Seg(s, false));
    return out;
  }
}

class _Seg {
  final String text;
  final bool isMath;
  _Seg(this.text, this.isMath);
}

extension _Take on String {
  String take(int n) => length <= n ? this : '${substring(0, n)}…';
}
