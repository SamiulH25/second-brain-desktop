import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../shared/theme.dart';

class SearchBarWithPills extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool focused;
  final String query;
  final String activeFilter;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onFilter;
  final VoidCallback onClear;
  const SearchBarWithPills({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.focused,
    required this.query,
    required this.activeFilter,
    required this.onChanged,
    required this.onFilter,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    const line = AppColors.line;
    return Column(children: [
      AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: focused ? AppColors.violet : line, width: focused ? 1.2 : 1),
          boxShadow: focused ? [BoxShadow(color: AppColors.violet.withValues(alpha: 0.18), blurRadius: 14, spreadRadius: 1)] : null,
        ),
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          onChanged: onChanged,
          style: GoogleFonts.inter(fontSize: 13, color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Search notes, tags, OCR…',
            hintStyle: GoogleFonts.inter(fontSize: 13, color: Colors.grey[500]),
            prefixIcon: Icon(Icons.search, size: 18, color: focused ? AppColors.violet : Colors.grey[600]),
            suffixIcon: query.isNotEmpty
                ? IconButton(icon: Icon(Icons.clear, size: 16, color: Colors.grey[500]), onPressed: onClear)
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
            isDense: true,
          ),
        ),
      ),
      const SizedBox(height: 10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          _pill('All', activeFilter == 'all', () => onFilter('all')),
          const SizedBox(width: 6),
          _pill('Handwritten', activeFilter == 'handwritten', () => onFilter('handwritten')),
          const SizedBox(width: 6),
          _pill('#physics', activeFilter == 'physics', () => onFilter('physics')),
        ]),
      ),
    ]);
  }

  Widget _pill(String label, bool sel, VoidCallback tap) => InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: sel ? AppColors.violet : AppColors.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: sel ? AppColors.violet : AppColors.line)),
          child: Text(label, style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: sel ? Colors.white : Colors.grey[400])),
        ),
      );
}
