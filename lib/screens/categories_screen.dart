import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/notes_provider.dart';
import '../theme/app_theme.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotesProvider>();
    final categories = provider.categories;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    AppTheme.primary,
                    AppTheme.secondary,
                  ],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.folder_copy_outlined,
                    color: Colors.white,
                    size: 34,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'ORGANIZE YOUR THOUGHTS',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.3,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Your Categories',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Choose a category to view its notes.',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x228B5CF6),
                  child: Icon(
                    Icons.notes_rounded,
                    color: AppTheme.primary,
                  ),
                ),
                title: const Text(
                  'All notes',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Show every active note'),
                trailing: Text('${provider.totalNotes}'),
                onTap: () {
                  provider.setCategoryFilter(null);
                  provider.setTagFilter(null);
                  Navigator.pop(context);
                },
              ),
            ),

            const SizedBox(height: 18),

            Text(
              'YOUR CATEGORIES (${categories.length})',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.3,
              ),
            ),

            const SizedBox(height: 12),

            if (categories.isEmpty)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Column(
                  children: [
                    Icon(
                      Icons.create_new_folder_outlined,
                      size: 55,
                      color: AppTheme.primary,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No categories yet',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Add a category while creating or editing a note.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
            else
              ...categories.map((category) {
                final count = provider.notes
                    .where((note) => note.category == category)
                    .length;

                final isSelected =
                    provider.selectedCategory == category;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            AppTheme.primary.withValues(alpha: 0.12),
                        child: const Icon(
                          Icons.folder_rounded,
                          color: AppTheme.primary,
                        ),
                      ),
                      title: Text(
                        category,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '$count ${count == 1 ? 'note' : 'notes'}',
                      ),
                      trailing: isSelected
                          ? const Icon(
                              Icons.check_circle,
                              color: AppTheme.primary,
                            )
                          : const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        provider.setCategoryFilter(category);
                        provider.setTagFilter(null);
                        Navigator.pop(context);
                      },
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}