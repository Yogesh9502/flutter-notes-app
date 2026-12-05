
import 'package:material_ui/material_ui.dart';

class EmptyNotesWidget extends StatelessWidget {
  final bool isSearching;

  const EmptyNotesWidget({
    super.key,
    this.isSearching = false,
  });

  @override
  Widget build(BuildContext context) {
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
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 18),
            Text(
              isSearching ? 'No notes found' : 'No notes yet',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              isSearching
                  ? 'Try searching with another keyword.'
                  : 'Create your first note and keep your ideas organized.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
