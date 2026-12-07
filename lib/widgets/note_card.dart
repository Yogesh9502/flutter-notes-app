import 'package:material_ui/material_ui.dart';

import '../models/note_model.dart';

class NoteCard extends StatelessWidget {
  final Note note;
  final VoidCallback onTap;
  final VoidCallback onPin;

  const NoteCard({
    super.key,
    required this.note,
    required this.onTap,
    required this.onPin,
  });

  String _relativeTime(DateTime date) {
    final difference = DateTime.now().difference(date);

    if (difference.inSeconds < 60) return 'Just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
    if (difference.inHours < 24) return '${difference.inHours}h ago';
    if (difference.inDays < 7) return '${difference.inDays}d ago';

    return '${date.day}/${date.month}/${date.year}';
  }

  Widget _metadataChip({
    required String label,
    required IconData icon,
    Color color = const Color(0xFF7C3AED),
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 90),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final noteColor = Color(note.colorValue);

    final tagsToShow = note.tags.take(3).toList();
    final remainingTags = note.tags.length - tagsToShow.length;

    return Hero(
      tag: 'note_${note.id}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  noteColor,
                  Color.lerp(
                    noteColor,
                    isDark ? const Color(0xFF12182A) : Colors.white,
                    0.12,
                  )!,
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: note.isPinned
                    ? const Color(0xFF8B5CF6).withValues(alpha: 0.65)
                    : (isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : Colors.black.withValues(alpha: 0.06)),
                width: note.isPinned ? 1.4 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: note.isPinned
                      ? const Color(0xFF8B5CF6).withValues(alpha: 0.16)
                      : Colors.black.withValues(alpha: isDark ? 0.16 : 0.05),
                  blurRadius: note.isPinned ? 18 : 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          note.title.isEmpty ? 'Untitled' : note.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.black87,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            height: 1.3,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: onPin,
                        tooltip: note.isPinned ? 'Unpin note' : 'Pin note',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        icon: Icon(
                          note.isPinned
                              ? Icons.push_pin
                              : Icons.push_pin_outlined,
                          color: note.isPinned
                              ? const Color(0xFF7C3AED)
                              : Colors.black54,
                          size: 18,
                        ),
                      ),
                    ],
                  ),

                  if (note.category != null &&
                      note.category!.trim().isNotEmpty) ...[
                    const SizedBox(height: 5),
                    _metadataChip(
                      label: note.category!,
                      icon: Icons.folder_outlined,
                    ),
                  ],

                  if (tagsToShow.isNotEmpty) ...[
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        ...tagsToShow.map(
                          (tag) => _metadataChip(
                            label: tag,
                            icon: Icons.sell_outlined,
                            color: const Color(0xFF0E7490),
                          ),
                        ),
                        if (remainingTags > 0)
                          _metadataChip(
                            label: '+$remainingTags',
                            icon: Icons.more_horiz,
                            color: Colors.black54,
                          ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 9),

                  Expanded(
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Text(
                        note.content.isEmpty
                            ? 'No additional content'
                            : note.content,
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 9),

                  Row(
                    children: [
                      const Icon(
                        Icons.access_time_rounded,
                        size: 13,
                        color: Colors.black54,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          _relativeTime(note.updatedAt),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (note.isPinned)
                        const Icon(
                          Icons.push_pin,
                          size: 13,
                          color: Color(0xFF7C3AED),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
