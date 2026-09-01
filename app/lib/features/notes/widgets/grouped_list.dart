import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/vault/vault.dart';
import '../../../shared/theme.dart';

class GroupedList extends StatelessWidget {
  final List<VaultNote> notes;
  final String? activeId;
  final void Function(VaultNote) onOpen;
  const GroupedList(
      {super.key,
      required this.notes,
      required this.activeId,
      required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.sizeOf(context).width < 600;
    final groups = <String, List<VaultNote>>{};
    for (final n in notes) {
      final dir = n.path.contains('/') ? n.path.split('/')[1] : 'inbox';
      groups.putIfAbsent(dir, () => []).add(n);
    }
    return ListView.builder(
      padding: EdgeInsets.symmetric(horizontal: isPhone ? 8 : 8, vertical: 6),
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      itemCount: groups.length,
      itemBuilder: (context, gi) {
        final e = groups.entries.elementAt(gi);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: EdgeInsets.only(left: 4, top: gi == 0 ? 6 : 14, bottom: 6),
            child: Row(children: [
              Text(e.key.toUpperCase(),
                  style: GoogleFonts.inter(
                      fontSize: 10,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey[600])),
              const SizedBox(width: 8),
              Expanded(child: Container(height: 1, color: const Color(0xFF2A2835).withValues(alpha: 0.6))),
              const SizedBox(width: 8),
              Text('${e.value.length}', style: GoogleFonts.jetBrainsMono(fontSize: 10, color: Colors.grey[700])),
            ]),
          ),
          ...e.value.map((n) => _NoteTile(
              note: n, isActive: n.id == activeId, isPhone: isPhone, onTap: () => onOpen(n))),
        ]);
      },
    );
  }
}

class _NoteTile extends StatelessWidget {
  final VaultNote note;
  final bool isActive;
  final bool isPhone;
  final VoidCallback onTap;
  const _NoteTile(
      {required this.note, required this.isActive, this.isPhone = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // Samsung Notes: 48dp min hit, larger preview, haptics, semantics
    return Semantics(
      button: true,
      label: note.title,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: InkWell(
          onTap: () {
            Feedback.forTap(context);
            onTap();
          },
          borderRadius: BorderRadius.circular(AppRadii.lg),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.only(bottom: 6),
            padding: EdgeInsets.all(isPhone ? 14 : 12),
            constraints: BoxConstraints(minHeight: isPhone ? 72 : 0),
            decoration: BoxDecoration(
              color: isActive ? AppColors.surface : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(
                  color: isActive
                      ? AppColors.violet.withValues(alpha: 0.35)
                      : Colors.transparent),
              boxShadow: isActive
                  ? [BoxShadow(color: AppColors.violet.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 2))]
                  : null,
            ),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text(note.title.isEmpty ? 'Untitled' : note.title,
                        style: GoogleFonts.inter(
                            fontSize: isPhone ? 13.5 : 12.5,
                            fontWeight: FontWeight.w600,
                            color: isActive ? Colors.white : Colors.grey[300]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis)),
                if (note.isHandwritten)
                  Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                          color: AppColors.warning, shape: BoxShape.circle)),
                if (isActive)
                  Container(
                      margin: const EdgeInsets.only(left: 6),
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(color: AppColors.violet, shape: BoxShape.circle)),
              ]),
              const SizedBox(height: 4),
              Text(note.body.replaceAll('\n', ' ').take(isPhone ? 88 : 74),
                  style: GoogleFonts.inter(
                      fontSize: isPhone ? 12 : 11.5, color: Colors.grey[500], height: 1.45),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 7),
              Row(children: [
                Expanded(child: Text(note.path, style: GoogleFonts.jetBrainsMono(fontSize: 10, color: Colors.grey[600]), overflow: TextOverflow.ellipsis)),
                if (note.tags.isNotEmpty)
                  Text('#${note.tags.first}', style: GoogleFonts.jetBrainsMono(fontSize: 10, color: AppColors.violet.withValues(alpha: 0.8))),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

extension _Take on String {
  String take(int n) => length <= n ? this : '${substring(0, n)}…';
}
