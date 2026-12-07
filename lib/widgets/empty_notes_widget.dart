import 'package:material_ui/material_ui.dart';

class EmptyNotesWidget extends StatelessWidget {
  final bool isSearching;

  const EmptyNotesWidget({
    super.key,
    this.isSearching = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSearching
                  ? Icons.search_off_rounded
                  : Icons.note_alt_outlined,
              size: 76,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 18),
            Text(
              isSearching ? 'No notes found' : 'No notes yet',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              isSearching
                  ? 'Try another keyword or clear your filters.'
                  : 'Create your first note and keep your ideas organized.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}