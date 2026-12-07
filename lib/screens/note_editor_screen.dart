import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/note_model.dart';
import '../providers/notes_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/note_color_picker.dart';

class NoteEditorScreen extends StatefulWidget {
  final Note? note;

  const NoteEditorScreen({super.key, this.note});

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late final TextEditingController _categoryController;
  late final TextEditingController _tagsController;

  late int _selectedColor;
  late bool _isPinned;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    final note = widget.note;

    _titleController = TextEditingController(text: note?.title ?? '');
    _contentController = TextEditingController(text: note?.content ?? '');
    _categoryController = TextEditingController(
      text: note?.category ?? '',
    );
    _tagsController = TextEditingController(
      text: note?.tags.join(', ') ?? '',
    );

    _selectedColor = note?.colorValue ?? 0xFFFFF1B8;
    _isPinned = note?.isPinned ?? false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    _categoryController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  List<String> _parseTags() {
    final tags = _tagsController.text
        .split(',')
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty)
        .toSet()
        .toList();

    return tags;
  }

  Future<void> _saveNote() async {
    if (_isSaving) return;

    final title = _titleController.text.trim();
    final content = _contentController.text.trim();
    final category = _categoryController.text.trim();
    final tags = _parseTags();

    if (title.isEmpty && content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a title or note content.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final provider = context.read<NotesProvider>();
      final normalizedCategory =
          category.isEmpty ? null : category;

      if (widget.note == null) {
        await provider.addNote(
          title: title,
          content: content,
          colorValue: _selectedColor,
          isPinned: _isPinned,
          category: normalizedCategory,
          tags: tags,
        );
      } else {
        final updatedNote = widget.note!.copyWith(
          title: title,
          content: content,
          colorValue: _selectedColor,
          isPinned: _isPinned,
          category: normalizedCategory,
          clearCategory: normalizedCategory == null,
          tags: tags,
        );

        await provider.updateNote(updatedNote);
      }

      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to save note: $e')),
      );

      setState(() => _isSaving = false);
    }
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required bool isDark,
    Widget? prefixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: prefixIcon,
      filled: true,
      fillColor: isDark ? AppTheme.darkSurface : Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: AppTheme.primary,
          width: 1.5,
        ),
      ),
    );
  }

  Widget _sectionLabel(String label, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.4,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.note != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondaryColor = isDark ? Colors.white60 : Colors.black54;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEditing ? 'Edit Note' : 'Create Note',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        actions: [
          IconButton(
            tooltip: _isPinned ? 'Unpin note' : 'Pin note',
            onPressed: () {
              setState(() => _isPinned = !_isPinned);
            },
            icon: Icon(
              _isPinned ? Icons.push_pin : Icons.push_pin_outlined,
              color: _isPinned ? AppTheme.primary : secondaryColor,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _isSaving ? null : _saveNote,
              icon: _isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded, size: 18),
              label: const Text('Save'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        isEditing
                            ? Icons.edit_note_rounded
                            : Icons.auto_awesome_rounded,
                        color: AppTheme.primary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEditing
                                ? 'REFINE YOUR THOUGHTS'
                                : 'CAPTURE YOUR IDEAS',
                            style: const TextStyle(
                              color: AppTheme.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isEditing
                                ? 'Make it better.'
                                : 'Every idea matters.',
                            style: TextStyle(
                              color: secondaryColor,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isPinned)
                      const Chip(
                        avatar: Icon(
                          Icons.push_pin,
                          size: 14,
                          color: AppTheme.primary,
                        ),
                        label: Text('PINNED'),
                      ),
                  ],
                ),

                const SizedBox(height: 24),

                _sectionLabel('NOTE TITLE', secondaryColor),
                TextField(
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: null,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                  decoration: _fieldDecoration(
                    hint: 'Give your note a title...',
                    isDark: isDark,
                  ),
                ),

                const SizedBox(height: 22),

                _sectionLabel('YOUR THOUGHTS', secondaryColor),
                TextField(
                  controller: _contentController,
                  minLines: 8,
                  maxLines: 16,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black87,
                    fontSize: 15,
                    height: 1.7,
                  ),
                  decoration: _fieldDecoration(
                    hint: 'Write anything on your mind...',
                    isDark: isDark,
                  ),
                ),

                const SizedBox(height: 22),

                _sectionLabel('CATEGORY', secondaryColor),
                TextField(
                  controller: _categoryController,
                  textCapitalization: TextCapitalization.words,
                  decoration: _fieldDecoration(
                    hint: 'e.g. Work, Personal, Ideas',
                    isDark: isDark,
                    prefixIcon: const Icon(
                      Icons.folder_outlined,
                      color: AppTheme.primary,
                    ),
                  ),
                ),

                const SizedBox(height: 7),
                Text(
                  'Use one category to organize this note.',
                  style: TextStyle(
                    color: secondaryColor,
                    fontSize: 11,
                  ),
                ),

                const SizedBox(height: 22),

                _sectionLabel('TAGS', secondaryColor),
                TextField(
                  controller: _tagsController,
                  textCapitalization: TextCapitalization.none,
                  decoration: _fieldDecoration(
                    hint: 'flutter, ideas, project',
                    isDark: isDark,
                    prefixIcon: const Icon(
                      Icons.sell_outlined,
                      color: AppTheme.primary,
                    ),
                  ),
                ),

                const SizedBox(height: 7),
                Text(
                  'Separate multiple tags with commas.',
                  style: TextStyle(
                    color: secondaryColor,
                    fontSize: 11,
                  ),
                ),

                const SizedBox(height: 22),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? AppTheme.darkSurface : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.05),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.palette_outlined,
                            color: AppTheme.primary,
                            size: 19,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Note appearance',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      NoteColorPicker(
                        selectedColor: _selectedColor,
                        onColorSelected: (color) {
                          setState(() => _selectedColor = color);
                        },
                      ),
                    ],
                  ),
                ),

                if (_isSaving) ...[
                  const SizedBox(height: 16),
                  const LinearProgressIndicator(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}