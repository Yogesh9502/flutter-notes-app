
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/notes_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotesProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.dark_mode_outlined),
              title: const Text('Dark mode'),
              subtitle: const Text('Change the application appearance'),
              value: provider.isDarkMode,
              onChanged: (_) => provider.toggleTheme(),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.note_alt_outlined),
              title: const Text('Total notes'),
              trailing: Text('${provider.totalNotes}'),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.push_pin_outlined),
              title: const Text('Pinned notes'),
              trailing: Text('${provider.pinnedNotes}'),
            ),
          ),
          const SizedBox(height: 24),
          const Center(
            child: Text(
              'Notes App',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 6),
          const Center(
            child: Text('Organize your thoughts, one note at a time.'),
          ),
        ],
      ),
    );
  }
}
