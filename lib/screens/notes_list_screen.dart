import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/note_model.dart';
import '../providers/notes_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/empty_notes_widget.dart';
import '../widgets/note_card.dart';
import 'categories_screen.dart';
import 'note_editor_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'trash_screen.dart';

class NotesListScreen extends StatelessWidget {
  const NotesListScreen({super.key});

  void _openEditor(BuildContext context, [Note? note]) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NoteEditorScreen(note: note)),
    );
  }

  void _openCategories(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CategoriesScreen()),
    );
  }

  void _openTrash(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TrashScreen()),
    );
  }

  void _openProfile(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  Future<void> _moveToTrash(BuildContext context, Note note) async {
    final provider = context.read<NotesProvider>();

    try {
      await provider.moveToTrash(note);

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '"${note.title.isEmpty ? 'Untitled' : note.title}" moved to Trash',
          ),
          action: SnackBarAction(
            label: 'UNDO',
            onPressed: () {
              provider.restoreFromTrash(note);
            },
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to move note to Trash: $e')),
      );
    }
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
      onDismissed: (_) {
        _moveToTrash(context, note);
      },
      child: NoteCard(
        note: note,
        onTap: () => _openEditor(context, note),
        onPin: () => provider.togglePin(note),
      ),
    );
  }

  Widget _buildFilters(BuildContext context, NotesProvider provider) {
    final theme = Theme.of(context);
    final secondary = theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: theme.dividerColor),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: provider.selectedCategory ?? '',
                hint: const Text('Category'),
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                style: TextStyle(
                  color: theme.colorScheme.onSurface,
                  fontSize: 12,
                ),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('All categories'),
                  ),
                  ...provider.categories.map(
                    (category) => DropdownMenuItem(
                      value: category,
                      child: Text(category, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
                onChanged: (value) {
                  provider.setCategoryFilter(
                    value == null || value.isEmpty ? null : value,
                  );
                },
              ),
            ),
          ),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: theme.dividerColor),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: provider.selectedTag ?? '',
                hint: const Text('Tag'),
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                style: TextStyle(
                  color: theme.colorScheme.onSurface,
                  fontSize: 12,
                ),
                items: [
                  const DropdownMenuItem(value: '', child: Text('All tags')),
                  ...provider.tags.map(
                    (tag) => DropdownMenuItem(
                      value: tag,
                      child: Text(tag, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
                onChanged: (value) {
                  provider.setTagFilter(
                    value == null || value.isEmpty ? null : value,
                  );
                },
              ),
            ),
          ),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: theme.dividerColor),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<NoteSortOption>(
                value: provider.sortOption,
                icon: const Icon(Icons.sort_rounded),
                style: TextStyle(
                  color: theme.colorScheme.onSurface,
                  fontSize: 12,
                ),
                items: const [
                  DropdownMenuItem(
                    value: NoteSortOption.recentlyUpdated,
                    child: Text('Recently updated'),
                  ),
                  DropdownMenuItem(
                    value: NoteSortOption.oldestUpdated,
                    child: Text('Oldest updated'),
                  ),
                  DropdownMenuItem(
                    value: NoteSortOption.titleAscending,
                    child: Text('Title A–Z'),
                  ),
                  DropdownMenuItem(
                    value: NoteSortOption.titleDescending,
                    child: Text('Title Z–A'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    provider.setSortOption(value);
                  }
                },
              ),
            ),
          ),

          if (provider.selectedCategory != null || provider.selectedTag != null)
            TextButton.icon(
              onPressed: provider.clearFilters,
              icon: const Icon(Icons.filter_alt_off, size: 16),
              label: const Text('Clear filters'),
              style: TextButton.styleFrom(
                foregroundColor: secondary,
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSyncStatus(BuildContext context, NotesProvider provider) {
    final theme = Theme.of(context);

    final message = provider.syncMessage ?? 'Checking synchronization...';

    final isSyncing = provider.isSyncing;
    final isSynced = message == 'Synced';

    final icon = isSyncing
        ? Icons.sync_rounded
        : isSynced
        ? Icons.cloud_done_rounded
        : Icons.cloud_off_rounded;

    final color = isSyncing
        ? AppTheme.secondary
        : isSynced
        ? Colors.green
        : Colors.orange;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Material(
          color: color.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: isSyncing ? null : provider.retrySync,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isSyncing)
                    SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: color,
                      ),
                    )
                  else
                    Icon(icon, size: 16, color: color),

                  const SizedBox(width: 8),

                  Text(
                    message,
                    style: TextStyle(
                      color: theme.colorScheme.onSurface,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  if (!isSyncing) ...[
                    const SizedBox(width: 7),
                    Icon(Icons.refresh_rounded, size: 14, color: color),
                  ],
                ],
              ),
            ),
          ),
        ),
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
                            fontSize: 15,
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
                    tooltip: 'Change view',
                    onTap: provider.toggleView,
                  ),

                  const SizedBox(width: 7),

                  _HeaderAction(
                    icon: Icons.person_outline_rounded,
                    tooltip: 'Profile',
                    onTap: () => _openProfile(context),
                  ),

                  const SizedBox(width: 7),

                  _HeaderAction(
                    icon: Icons.settings_outlined,
                    tooltip: 'Settings',
                    onTap: () => _openSettings(context),
                  ),
                ],
              ),
            ),

            // CLOUD SYNCHRONIZATION STATUS
            _buildSyncStatus(context, provider),

            // MAIN INTRODUCTION
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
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
                              'All your thoughts, in one place.',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 60,
                        height: 60,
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
                          size: 30,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 15,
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
                          size: 26,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${provider.totalNotes} notes created',
                                style: TextStyle(
                                  color: foreground,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${provider.pinnedNotes} pinned · '
                                '${provider.trashCount} in Trash',
                                style: TextStyle(
                                  color: secondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Open Trash',
                          onPressed: () => _openTrash(context),
                          icon: Badge(
                            label: Text('${provider.trashCount}'),
                            isLabelVisible: provider.trashCount > 0,
                            child: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // SEARCH
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              child: TextField(
                onChanged: provider.setSearchQuery,
                decoration: InputDecoration(
                  hintText: 'Search title, content, category or tag...',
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

            // CATEGORY / TAG / SORT FILTERS
            _buildFilters(context, provider),

            // COLLECTION HEADER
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
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () => _openCategories(context),
                    icon: const Icon(Icons.folder_outlined, size: 16),
                    label: const Text('Categories'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ),

            // NOTES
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
      final hasFilters =
          provider.selectedCategory != null || provider.selectedTag != null;

      return EmptyNotesWidget(
        isSearching: provider.totalNotes > 0 || hasFilters,
      );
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
                  height: 205,
                  child: _buildNoteItem(context, notes[index]),
                ),
              );
            },
          );
        }

        final width = constraints.maxWidth;

        final columns = width < 520
            ? 1
            : width < 850
            ? 2
            : width < 1200
            ? 3
            : 4;

        final cardHeight = width < 520 ? 230.0 : 255.0;

        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 110),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: cardHeight,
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
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Icon(
              icon,
              size: 20,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
