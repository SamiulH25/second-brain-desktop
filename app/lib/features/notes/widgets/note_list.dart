import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/vault/vault.dart';
import 'grouped_list.dart';

class NoteListPane extends StatelessWidget {
  final List<VaultNote> filtered;
  final String query;
  final String? activeId;
  final void Function(VaultNote) onOpen;
  final VoidCallback onCreate;
  const NoteListPane({super.key, required this.filtered, required this.query, required this.activeId, required this.onOpen, required this.onCreate});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: filtered.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.note_outlined, color: Colors.grey[700], size: 32),
                  const SizedBox(height: 10),
                  Text(query.isEmpty ? 'No notes yet' : 'No matches for "$query"', style: GoogleFonts.inter(color: Colors.grey[600], fontSize: 13), textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton.icon(onPressed: onCreate, icon: const Icon(Icons.add, size: 16), label: const Text('New note'), style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B7FF5))),
                ]),
              ),
            )
          : GroupedList(notes: filtered, activeId: activeId, onOpen: onOpen),
    );
  }
}
