import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/journal_provider.dart';
import '../providers/library_provider.dart';
import '../providers/lists_provider.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final lists = context.watch<ListsProvider>();
    final journal = context.watch<JournalProvider>();

    final screens = [
      _PlaceholderTab(
        icon: Icons.menu_book_rounded,
        title: 'Libreria',
        subtitle:
            '${library.allItems.length} contenuti • ${library.authors.length} autori • ${library.categories.length} categorie',
      ),
      _PlaceholderTab(
        icon: Icons.bookmarks_rounded,
        title: 'Liste di lettura',
        subtitle: '${lists.lists.length} liste salvate',
      ),
      _PlaceholderTab(
        icon: Icons.edit_note_rounded,
        title: 'Diario e Note',
        subtitle:
            '${journal.sessions.length} sessioni • ${journal.allEntries.length} note/citazioni',
      ),
      _PlaceholderTab(
        icon: Icons.bar_chart_rounded,
        title: 'Statistiche',
        subtitle: 'Qui inseriremo i grafici fl_chart e gli obiettivi annuali',
      ),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Libreria',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmarks_outlined),
            selectedIcon: Icon(Icons.bookmarks_rounded),
            label: 'Liste',
          ),
          NavigationDestination(
            icon: Icon(Icons.edit_note_outlined),
            selectedIcon: Icon(Icons.edit_note_rounded),
            label: 'Diario',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart_rounded),
            label: 'Statistiche',
          ),
        ],
      ),
    );
  }
}

class _PlaceholderTab extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _PlaceholderTab({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 64, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text(title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}