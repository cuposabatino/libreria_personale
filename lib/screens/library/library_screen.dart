import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/reading_item.dart';
import '../../providers/library_provider.dart';
import 'item_detail_screen.dart';
import 'item_form_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showFeedbackSnackBar(String? message) {
    if (message == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 5),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final items = library.filteredItems;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Libreria'),
        actions: [
          // Menu ordinamento
          PopupMenuButton<String>(
            tooltip: 'Ordina per',
            icon: const Icon(Icons.sort_rounded),
            initialValue: library.sortBy,
            onSelected: library.setSortBy,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'recent', child: Text('Più recenti')),
              PopupMenuItem(value: 'title', child: Text('Titolo (A-Z)')),
              PopupMenuItem(value: 'rating', child: Text('Valutazione')),
            ],
          ),
          // Pulsante filtri avanzati con badge se attivi
          IconButton(
            tooltip: 'Filtri avanzati',
            onPressed: () => _openFilterSheet(context),
            icon: Badge(
              isLabelVisible: library.hasActiveFilters,
              child: const Icon(Icons.tune_rounded),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Barra di ricerca
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: library.setSearchQuery,
              decoration: InputDecoration(
                hintText: 'Cerca per titolo, autore o genere...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: library.searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          library.setSearchQuery('');
                        },
                      )
                    : null,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),

          // Chip rapidi per stato di lettura
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _statusChip(library, null, 'Tutti'),
                const SizedBox(width: 8),
                _statusChip(library, 'In lettura', 'In lettura'),
                const SizedBox(width: 8),
                _statusChip(library, 'Da leggere', 'Da leggere'),
                const SizedBox(width: 8),
                _statusChip(library, 'Letto', 'Letti'),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Elenco contenuti
          Expanded(
            child: library.isLoading
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.menu_book_outlined,
                                size: 56,
                                color: theme.colorScheme.outline,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Nessun contenuto trovato',
                                style: theme.textTheme.titleMedium,
                              ),
                              if (library.hasActiveFilters ||
                                  library.searchQuery.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    library.setSearchQuery('');
                                    library.clearFilters();
                                  },
                                  child: const Text('Azzera ricerca e filtri'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          return _ReadingItemCard(item: items[index]);
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final message = await Navigator.push<String>(
            context,
            MaterialPageRoute(builder: (_) => const ItemFormScreen()),
          );
          _showFeedbackSnackBar(message);
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Aggiungi'),
      ),
    );
  }

  Widget _statusChip(LibraryProvider library, String? status, String label) {
    final isSelected = library.selectedStatus == status;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => library.setStatusFilter(status),
    );
  }

  void _openFilterSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _FilterBottomSheet(),
    );
  }
}

class _ReadingItemCard extends StatelessWidget {
  final ReadingItem item;

  const _ReadingItemCard({required this.item});

  Color _statusColor(BuildContext context) {
    switch (item.status) {
      case 'Letto':
        return Colors.green;
      case 'In lettura':
        return Colors.orange;
      default:
        return Theme.of(context).colorScheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = _statusColor(context);

    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          if (item.id == null) return;
          final message = await Navigator.push<String>(
            context,
            MaterialPageRoute(
              builder: (_) => ItemDetailScreen(itemId: item.id!),
            ),
          );
          if (message != null && context.mounted) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(message),
                  duration: const Duration(seconds: 5),
                ),
              );
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Titolo + Stato
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      item.status,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 4),

              // Autore
              Text(
                item.authorName ?? 'Autore sconosciuto',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),

              const SizedBox(height: 10),

              // Badge Tipologia, Categoria e Valutazione
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _infoBadge(context, item.type, Icons.category_outlined),
                  if (item.categoryName != null)
                    _infoBadge(
                      context,
                      item.categoryName!,
                      Icons.label_outline_rounded,
                    ),
                  if (item.rating > 0)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 16,
                          color: Colors.amber,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          item.rating.toStringAsFixed(1),
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                ],
              ),

              // Barra di avanzamento per i contenuti in lettura
              if (item.totalPages > 0 && item.status == 'In lettura') ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: item.progress,
                          minHeight: 7,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${item.currentPage}/${item.totalPages} pag.',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoBadge(BuildContext context, String text, IconData icon) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(text, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _FilterBottomSheet extends StatelessWidget {
  const _FilterBottomSheet();

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final theme = Theme.of(context);
    const types = ['Libro', 'Fumetto', 'Articolo', 'Saggio'];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Filtri avanzati', style: theme.textTheme.titleLarge),
                TextButton(
                  onPressed: () {
                    library.clearFilters();
                    Navigator.pop(context);
                  },
                  child: const Text('Azzera'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Filtro Categoria
            DropdownButtonFormField<int?>(
              value: library.selectedCategoryId,
              decoration: const InputDecoration(
                labelText: 'Genere / Categoria',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Tutte le categorie'),
                ),
                ...library.categories.map(
                  (c) => DropdownMenuItem<int?>(
                    value: c.id,
                    child: Text(c.name),
                  ),
                ),
              ],
              onChanged: library.setCategoryFilter,
            ),
            const SizedBox(height: 14),

            // Filtro Autore
            DropdownButtonFormField<int?>(
              value: library.selectedAuthorId,
              decoration: const InputDecoration(
                labelText: 'Autore',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Tutti gli autori'),
                ),
                ...library.authors.map(
                  (a) => DropdownMenuItem<int?>(
                    value: a.id,
                    child: Text(a.name),
                  ),
                ),
              ],
              onChanged: library.setAuthorFilter,
            ),
            const SizedBox(height: 14),

            // Filtro Tipologia
            DropdownButtonFormField<String?>(
              value: library.selectedType,
              decoration: const InputDecoration(
                labelText: 'Tipologia',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Tutte le tipologie'),
                ),
                ...types.map(
                  (t) => DropdownMenuItem<String?>(value: t, child: Text(t)),
                ),
              ],
              onChanged: library.setTypeFilter,
            ),
            const SizedBox(height: 16),

            // Valutazione minima
            Text(
              'Valutazione minima: ${library.minRating == 0 ? "Qualsiasi" : "${library.minRating.toStringAsFixed(1)} ★"}',
              style: theme.textTheme.bodyMedium,
            ),
            Slider(
              value: library.minRating,
              min: 0,
              max: 5,
              divisions: 10,
              label: library.minRating.toStringAsFixed(1),
              onChanged: library.setMinRating,
            ),
            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Applica filtri'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}