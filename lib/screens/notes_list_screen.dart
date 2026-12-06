import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/note_model.dart';
import '../providers/notes_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/empty_notes_widget.dart';
import '../widgets/note_card.dart';
import 'note_editor_screen.dart';
import 'settings_screen.dart';

class NotesListScreen extends StatelessWidget {
  const NotesListScreen({super.key});

  void _openEditor(BuildContext context, [Note? note]) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NoteEditorScreen(note: note)),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  Future<void> _deleteWithUndo(BuildContext context, Note note) async {
    final provider = context.read<NotesProvider>();

    await provider.deleteNote(note.id);

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '"${note.title.isEmpty ? 'Untitled' : note.title}" deleted',
        ),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () {
            provider.restoreNote(note);
          },
        ),
      ),
    );
  }

  Widget _buildNoteItem(BuildContext context, Note note) {
    final provider = context.read<NotesProvider>();

    return Dismissible(
      key: ValueKey(note.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.all(6),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: Colors.red.shade600,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white, size: 28),
      ),
      onDismissed: (_) => _deleteWithUndo(context, note),
      child: NoteCard(
        note: note,
        onTap: () => _openEditor(context, note),
        onPin: () => provider.togglePin(note),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotesProvider>();
    final notes = provider.notes;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final foreground = theme.colorScheme.onSurface;
    final secondary = theme.colorScheme.onSurfaceVariant;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // TOP HEADER
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppTheme.primary, AppTheme.secondary],
                      ),
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primary.withValues(alpha: 0.25),
                          blurRadius: 16,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 25,
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'NOTES',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2,
                            color: secondary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Your workspace for ideas',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: foreground,
                          ),
                        ),
                      ],
                    ),
                  ),

                  _HeaderAction(
                    icon: provider.isGridView
                        ? Icons.view_list_rounded
                        : Icons.grid_view_rounded,
                    tooltip: provider.isGridView
                        ? 'Switch to list view'
                        : 'Switch to grid view',
                    onTap: provider.toggleView,
                  ),

                  const SizedBox(width: 9),

                  _HeaderAction(
                    icon: Icons.settings_outlined,
                    tooltip: 'Settings',
                    onTap: () => _openSettings(context),
                  ),
                ],
              ),
            ),

            // MAIN CONTENT HEADER
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'THINK. WRITE. CREATE.',
                              style: TextStyle(
                                color: AppTheme.secondary,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.8,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'My Notes',
                              style: theme.textTheme.headlineLarge?.copyWith(
                                fontSize: 32,
                                letterSpacing: -1,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'All your thoughts, in one place. Organize, edit, and create notes effortlessly.',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),

                      Container(
                        width: 65,
                        height: 65,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppTheme.primary.withValues(alpha: 0.12),
                          border: Border.all(
                            color: AppTheme.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: const Icon(
                          Icons.lightbulb_outline_rounded,
                          color: AppTheme.primary,
                          size: 31,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // NOTES STATISTICS
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 17,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isDark
                            ? const [Color(0xFF191C38), Color(0xFF17283A)]
                            : const [Color(0xFFEDE8FF), Color(0xFFE2F8FC)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppTheme.primary.withValues(alpha: 0.15),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.description_outlined,
                          color: AppTheme.primary,
                          size: 27,
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${provider.totalNotes} notes created',
                                style: TextStyle(
                                  color: foreground,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Your ideas are safely organized.',
                                style: TextStyle(
                                  color: secondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.auto_awesome,
                            color: AppTheme.primary,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // SEARCH BAR
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: TextField(
                onChanged: provider.setSearchQuery,
                decoration: InputDecoration(
                  hintText: 'Search your thoughts...',
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppTheme.secondary,
                  ),
                  suffixIcon: IconButton(
                    tooltip: 'Clear search',
                    onPressed: () => provider.setSearchQuery(''),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ),
            ),

            // NOTES SECTION TITLE
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: [
                  Text(
                    'YOUR COLLECTION',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                      color: secondary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${notes.length} displayed',
                    style: TextStyle(
                      fontSize: 11,
                      color: secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

            // NOTES CONTENT
            Expanded(child: _buildBody(context, provider, notes)),
          ],
        ),
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        elevation: 8,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Create Note',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.3),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    NotesProvider provider,
    List<Note> notes,
  ) {
    if (provider.isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.secondary),
      );
    }

    if (provider.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: Colors.redAccent,
              ),
              const SizedBox(height: 12),
              Text(provider.errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: provider.loadNotes,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (notes.isEmpty) {
      return EmptyNotesWidget(isSearching: provider.totalNotes > 0);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (!provider.isGridView) {
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 110),
            itemCount: notes.length,
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SizedBox(
                  height: 180,
                  child: _buildNoteItem(context, notes[index]),
                ),
              );
            },
          );
        }

        final width = constraints.maxWidth;

        final columns = width >= 1100
            ? 4
            : width >= 700
            ? 3
            : 2;

        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 110),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 220,
          ),
          itemCount: notes.length,
          itemBuilder: (context, index) {
            return _buildNoteItem(context, notes[index]);
          },
        );
      },
    );
  }
}

class _HeaderAction extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _HeaderAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Theme.of(context).colorScheme.surface
            .withValues(alpha: isDark ? 0.8 : 1),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Theme.of(context).dividerColor.withValues(alpha: 0.5),
              ),
            ),
            child: Icon(
              icon,
              size: 21,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
