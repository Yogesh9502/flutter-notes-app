
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/note_model.dart';
import '../providers/notes_provider.dart';
import '../widgets/empty_notes_widget.dart';
import '../widgets/note_card.dart';
import 'note_editor_screen.dart';
import 'settings_screen.dart';

class NotesListScreen extends StatelessWidget {
  const NotesListScreen({super.key});

  void _openEditor(BuildContext context, [Note? note]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NoteEditorScreen(note: note),
      ),
    );
  }

  Future<void> _deleteWithUndo(
    BuildContext context,
    Note note,
  ) async {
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

  Widget _buildNoteItem(
    BuildContext context,
    Note note,
    bool isGrid,
  ) {
    final provider = context.read<NotesProvider>();

    final card = NoteCard(
      note: note,
      onTap: () => _openEditor(context, note),
      onPin: () => provider.togglePin(note),
    );

    return Dismissible(
      key: ValueKey(note.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.all(6),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: Colors.red.shade600,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(
          Icons.delete_outline,
          color: Colors.white,
          size: 28,
        ),
      ),
      onDismissed: (_) => _deleteWithUndo(context, note),
      child: card,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotesProvider>();
    final notes = provider.notes;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Notes',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: provider.isGridView ? 'List view' : 'Grid view',
            onPressed: provider.toggleView,
            icon: Icon(
              provider.isGridView
                  ? Icons.view_list_rounded
                  : Icons.grid_view_rounded,
            ),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const SettingsScreen(),
                ),
              );
            },
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: TextField(
                onChanged: provider.setSearchQuery,
                decoration: InputDecoration(
                  hintText: 'Search your notes...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: 'Clear search',
                    onPressed: () => provider.setSearchQuery(''),
                    icon: const Icon(Icons.close),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _buildBody(
                context,
                provider,
                notes,
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context),
        icon: const Icon(Icons.add),
        label: const Text('New Note'),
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
        child: CircularProgressIndicator(),
      );
    }

    if (provider.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 12),
              Text(provider.errorMessage!),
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
      return EmptyNotesWidget(
        isSearching: provider.totalNotes > 0,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (!provider.isGridView) {
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 100),
            itemCount: notes.length,
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SizedBox(
                  height: 180,
                  child: _buildNoteItem(
                    context,
                    notes[index],
                    false,
                  ),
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
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 100),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 220,
          ),
          itemCount: notes.length,
          itemBuilder: (context, index) {
            return _buildNoteItem(
              context,
              notes[index],
              true,
            );
          },
        );
      },
    );
  }
}
