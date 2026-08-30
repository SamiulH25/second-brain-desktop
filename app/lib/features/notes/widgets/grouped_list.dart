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
    final groups = <String, List<VaultNote>>{};
    for (final n in notes) {
      final dir = n.path.contains('/') ? n.path.split('/')[1] : 'inbox';
      groups.putIfAbsent(dir, () => []).add(n);
    }
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      children: groups.entries.expand((e) {
        return [
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 12, bottom: 6),
            child: Text(e.key,
                style: GoogleFonts.inter(
                    fontSize: 10,
                    letterSpacing: 1.0,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey[600])),
          ),
          ...e.value.map((n) => _NoteTile(
              note: n, isActive: n.id == activeId, onTap: () => onOpen(n))),
        ];
      }).toList(),
    );
  }
}

class _NoteTile extends StatelessWidget {
  final VaultNote note;
  final bool isActive;
  final VoidCallback onTap;
  const _NoteTile(
      {required this.note, required this.isActive, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isActive ? AppColors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(
                color: isActive
                    ? AppColors.violet.withValues(alpha: 0.35)
                    : Colors.transparent),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(note.title,
                      style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: isActive ? Colors.white : Colors.grey[300]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis)),
              if (note.isHandwritten)
                Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                        color: AppColors.warning, shape: BoxShape.circle)),
            ]),
            const SizedBox(height: 4),
            Text(note.body.replaceAll('\n', ' ').take(74),
                style: GoogleFonts.inter(
                    fontSize: 11.5, color: Colors.grey[500], height: 1.45),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 7),
            Text(note.path,
                style: GoogleFonts.jetBrainsMono(
                    fontSize: 10, color: Colors.grey[600])),
          ]),
        ),
      ),
    );
  }
}

extension _Take on String {
  String take(int n) => length <= n ? this : '${substring(0, n)}…';
}
