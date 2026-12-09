import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/reading_item.dart';
import '../../providers/library_provider.dart';
import 'item_detail_screen.dart';
import 'item_form_screen.dart';
import '../../providers/lists_provider.dart';
import '../../providers/journal_provider.dart';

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
    final listsProvider = context.watch<ListsProvider>();
    final journalProvider = context.watch<JournalProvider>();
    final kw = library.noteKeyword.trim().toLowerCase();

    final items = library.filteredItems.where((item) {
      if (library.onlyFavorites && !listsProvider.isItemFavorite(item.id)) {
        return false;
      }
      if (library.selectedListId != null &&
          !listsProvider.isItemInList(library.selectedListId!, item.id)) {
        return false;
      }
      if (kw.isNotEmpty) {
        final inItemNotes = item.notes?.toLowerCase().contains(kw) ?? false;
        final inJournalEntries = journalProvider.allEntries.any(
          (e) =>
              e.itemId == item.id &&
              (e.content.toLowerCase().contains(kw) ||
                  (e.tags?.toLowerCase().contains(kw) ?? false)),
        );
        if (!inItemNotes && !inJournalEntries) return false;
      }
      return true;
    }).toList();

  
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
                hintText: 'Cerca per titolo, autore, genere o tipologia...',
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
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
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
    final listsProvider = context.watch<ListsProvider>();
    final isFavorite = listsProvider.isItemFavorite(item.id);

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

             // Badge Tipologia, Categoria, Valutazione + Cuore in basso a destra
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Wrap(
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
                  ),
                  if (item.id != null)
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => listsProvider.toggleItemFavorite(item.id!),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: isFavorite
                              ? Colors.red
                              : theme.colorScheme.onSurfaceVariant,
                          size: 22,
                        ),
                      ),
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

class _FilterBottomSheet extends StatefulWidget {
  const _FilterBottomSheet();

  @override
  State<_FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<_FilterBottomSheet> {
  late final TextEditingController _keywordController;

  static const List<String> _types = [
    'Libro',
    'Fumetto',
    'Manga',
    'Graphic Novel',
    'Articolo',
    'Saggio',
    'Manuale',
    'Rivista',
    'Audiolibro',
    'E-book',
    'Tesi / Dispensa',
  ];

  @override
  void initState() {
    super.initState();
    final initialKw = context.read<LibraryProvider>().noteKeyword;
    _keywordController = TextEditingController(text: initialKw);
  }

  @override
  void dispose() {
    _keywordController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final library = context.read<LibraryProvider>();
    final initial = isFrom
        ? (library.completedFrom ?? DateTime.now())
        : (library.completedTo ?? library.completedFrom ?? DateTime.now());

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;

    if (isFrom) {
      final currentTo = library.completedTo;
      library.setCompletedPeriod(
        picked,
        currentTo != null && currentTo.isBefore(picked) ? picked : currentTo,
      );
    } else {
      final currentFrom = library.completedFrom;
      library.setCompletedPeriod(
        currentFrom != null && currentFrom.isAfter(picked)
            ? picked
            : currentFrom,
        picked,
      );
    }
  }

  Widget _buildOptionWithCount(
    BuildContext context,
    String label,
    int count,
  ) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '$count',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final listsProvider = context.watch<ListsProvider>();
    final theme = Theme.of(context);

    final allItems = library.allItems;
    final favoritesCount =
        allItems.where((item) => listsProvider.isItemFavorite(item.id)).length;

    final categoryCounts = <int, int>{};
    final authorCounts = <int, int>{};
    final typeCounts = <String, int>{};

    for (final item in allItems) {
      if (item.categoryId != null) {
        categoryCounts[item.categoryId!] =
            (categoryCounts[item.categoryId!] ?? 0) + 1;
      }
      if (item.authorId != null) {
        authorCounts[item.authorId!] =
            (authorCounts[item.authorId!] ?? 0) + 1;
      }
      typeCounts[item.type] = (typeCounts[item.type] ?? 0) + 1;
    }

    const excludedGenres = {'manga', 'basi di dati', 'controlli automatici'};
    final validGenres = library.categories
        .where((c) => !excludedGenres.contains(c.name.trim().toLowerCase()))
        .toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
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
                    _keywordController.clear();
                    library.clearFilters();
                    Navigator.pop(context);
                  },
                  child: const Text('Azzera'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Filtro Genere
            DropdownButtonFormField<int?>(
              isExpanded: true,
              initialValue: library.selectedCategoryId,
              decoration: const InputDecoration(
                labelText: 'Genere',
                border: OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem<int?>(
                  value: null,
                  child: _buildOptionWithCount(
                    context,
                    'Tutti i generi',
                    allItems.length,
                  ),
                ),
                ...validGenres.map(
                  (c) => DropdownMenuItem<int?>(
                    value: c.id,
                    child: _buildOptionWithCount(
                      context,
                      c.name,
                      c.id != null ? (categoryCounts[c.id!] ?? 0) : 0,
                    ),
                  ),
                ),
              ],
              onChanged: library.setCategoryFilter,
            ),
            const SizedBox(height: 14),

            // Filtro Autore
            DropdownButtonFormField<int?>(
              isExpanded: true,
              initialValue: library.selectedAuthorId,
              decoration: const InputDecoration(
                labelText: 'Autore',
                border: OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem<int?>(
                  value: null,
                  child: _buildOptionWithCount(
                    context,
                    'Tutti gli autori',
                    allItems.length,
                  ),
                ),
                ...library.authors.map(
                  (a) => DropdownMenuItem<int?>(
                    value: a.id,
                    child: _buildOptionWithCount(
                      context,
                      a.name,
                      a.id != null ? (authorCounts[a.id!] ?? 0) : 0,
                    ),
                  ),
                ),
              ],
              onChanged: library.setAuthorFilter,
            ),
            const SizedBox(height: 14),

            // Filtro Tipologia
            DropdownButtonFormField<String?>(
              isExpanded: true,
              initialValue: library.selectedType,
              decoration: const InputDecoration(
                labelText: 'Tipologia',
                border: OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: _buildOptionWithCount(
                    context,
                    'Tutte le tipologie',
                    allItems.length,
                  ),
                ),
                ..._types.map(
                  (t) => DropdownMenuItem<String?>(
                    value: t,
                    child: _buildOptionWithCount(
                      context,
                      t,
                      typeCounts[t] ?? 0,
                    ),
                  ),
                ),
              ],
              onChanged: library.setTypeFilter,
            ),
            const SizedBox(height: 14),

            // 1. Box: Contenuti presenti in una determinata lista
            DropdownButtonFormField<int?>(
              isExpanded: true,
              initialValue: listsProvider.lists.any((l) => l.id == library.selectedListId)
                  ? library.selectedListId
                  : null,
              decoration: const InputDecoration(
                labelText: 'Presente nella lista',
                prefixIcon: Icon(Icons.bookmarks_outlined),
                border: OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem<int?>(
                  value: null,
                  child: _buildOptionWithCount(
                    context,
                    'Qualsiasi lista',
                    allItems.length,
                  ),
                ),
                ...listsProvider.lists
                    .where((l) => l.id != null)
                    .map(
                      (l) => DropdownMenuItem<int?>(
                        value: l.id,
                        child: _buildOptionWithCount(
                          context,
                          l.name,
                          listsProvider.countItemsInList(l.id!),
                        ),
                      ),
                    ),
              ],
              onChanged: library.setListFilter,
            ),
            const SizedBox(height: 14),

            // 2. Box: Note o citazioni per parola chiave
            TextField(
              controller: _keywordController,
              onChanged: library.setNoteKeyword,
              decoration: InputDecoration(
                labelText: 'Note o citazioni (parola chiave)',
                hintText: 'Es. filosofia, finale, esame...',
                prefixIcon: const Icon(Icons.format_quote_outlined),
                suffixIcon: _keywordController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _keywordController.clear();
                          library.setNoteKeyword('');
                        },
                      )
                    : null,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),

            // 3. Box: Letture completate in un certo periodo
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (library.completedFrom != null ||
                        library.completedTo != null)
                    ? theme.colorScheme.primary.withValues(alpha: 0.06)
                    : theme.colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (library.completedFrom != null ||
                          library.completedTo != null)
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outline,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.event_available_outlined,
                        size: 20,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Letture completate nel periodo',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (library.completedFrom != null ||
                          library.completedTo != null)
                        GestureDetector(
                          onTap: () => library.setCompletedPeriod(null, null),
                          child: Text(
                            'Pulisci',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickDate(isFrom: true),
                          icon: const Icon(Icons.calendar_today_outlined, size: 16),
                          label: Text(
                            library.completedFrom != null
                                ? 'Dal ${_formatDate(library.completedFrom!)}'
                                : 'Dal...',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickDate(isFrom: false),
                          icon: const Icon(Icons.calendar_today_outlined, size: 16),
                          label: Text(
                            library.completedTo != null
                                ? 'Al ${_formatDate(library.completedTo!)}'
                                : 'Al...',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Box filtro Preferiti
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => library.setOnlyFavorites(!library.onlyFavorites),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: library.onlyFavorites
                      ? Colors.red.withValues(alpha: 0.08)
                      : theme.colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: library.onlyFavorites
                        ? Colors.redAccent
                        : theme.colorScheme.outline,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Icon(
                      library.onlyFavorites
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: library.onlyFavorites
                          ? Colors.red
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'È tra i preferiti?',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: library.onlyFavorites
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '$favoritesCount',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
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