import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/author.dart';
import '../../models/category.dart';
import '../../models/reading_item.dart';
import '../../models/reading_list.dart';
import '../../providers/library_provider.dart';
import '../../providers/lists_provider.dart';
import 'list_detail_screen.dart';

class ListsScreen extends StatefulWidget {
  const ListsScreen({super.key});

  @override
  State<ListsScreen> createState() => _ListsScreenState();
}

class _ListsScreenState extends State<ListsScreen> {
  int _selectedTab = 0; // 0 = Le mie liste, 1 = Consigliati
  String _searchQuery = '';
  String _selectedStatus = 'Tutte';
  String _recommendationFilter = 'Tutti'; // 'Tutti', 'Per genere', 'Studio / Esami'

  static const List<String> _statusFilters = [
    'Tutte',
    'Attiva',
    'Completata',
    'Da leggere',
  ];

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 5),
        ),
      );
  }

  Future<void> _addRecommendedToLibrary(_RecommendedBook rec) async {
    final library = context.read<LibraryProvider>();

    // Trova o crea l'autore
    int? authorId;
    final existingAuthor = library.authors.where(
      (a) => a.name.trim().toLowerCase() == rec.author.trim().toLowerCase(),
    );
    if (existingAuthor.isNotEmpty) {
      authorId = existingAuthor.first.id;
    } else {
      authorId = await library.addAuthor(Author(name: rec.author));
    }

    // Trova o crea la categoria
    int? categoryId;
    final existingCategory = library.categories.where(
      (c) => c.name.trim().toLowerCase() == rec.category.trim().toLowerCase(),
    );
    if (existingCategory.isNotEmpty) {
      categoryId = existingCategory.first.id;
    } else {
      categoryId = await library.addCategory(Category(name: rec.category));
    }

    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final newItem = ReadingItem(
      title: rec.title,
      authorId: authorId,
      categoryId: categoryId,
      type: rec.type,
      publicationYear: rec.year,
      totalPages: rec.pages,
      currentPage: 0,
      status: 'Da leggere',
      rating: 0.0,
      notes: rec.reason,
      createdAt: today,
    );

    await library.addItem(newItem);
    _showSnackBar('Contenuto "${rec.title}" aggiunto alla libreria');
  }

  @override
  Widget build(BuildContext context) {
    final listsProvider = context.watch<ListsProvider>();
    final library = context.watch<LibraryProvider>();
    final allLists = listsProvider.lists;

    final filteredLists = allLists.where((list) {
      final matchesStatus =
          _selectedStatus == 'Tutte' || list.status == _selectedStatus;
      final q = _searchQuery.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          list.name.toLowerCase().contains(q) ||
          (list.description?.toLowerCase().contains(q) ?? false);
      return matchesStatus && matchesQuery;
    }).toList();

    final recommendations = _buildRecommendations(library.allItems);
    final filteredRecommendations = recommendations.where((r) {
      if (_recommendationFilter == 'Per genere') return !r.isStudy;
      if (_recommendationFilter == 'Studio / Esami') return r.isStudy;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Liste di lettura'),
      ),
      body: listsProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Selettore sezione: Le mie liste vs Consigliati
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<int>(
                      segments: const [
                        ButtonSegment<int>(
                          value: 0,
                          icon: Icon(Icons.bookmarks_outlined),
                          label: Text('Le mie liste'),
                        ),
                        ButtonSegment<int>(
                          value: 1,
                          icon: Icon(Icons.auto_awesome_outlined),
                          label: Text('Consigliati'),
                        ),
                      ],
                      selected: {_selectedTab},
                      onSelectionChanged: (selection) {
                        setState(() => _selectedTab = selection.first);
                      },
                    ),
                  ),
                ),

                if (_selectedTab == 0) ...[
                  // Barra di ricerca liste
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: SearchBar(
                      hintText: 'Cerca lista per nome o descrizione...',
                      leading: const Icon(Icons.search),
                      trailing: _searchQuery.isNotEmpty
                          ? [
                              IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () =>
                                    setState(() => _searchQuery = ''),
                              ),
                            ]
                          : null,
                      onChanged: (value) =>
                          setState(() => _searchQuery = value),
                    ),
                  ),

                  // Chip filtro stato liste
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _statusFilters.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final status = _statusFilters[index];
                        final isSelected = _selectedStatus == status;
                        return FilterChip(
                          label: Text(status),
                          selected: isSelected,
                          onSelected: (_) =>
                              setState(() => _selectedStatus = status),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Elenco delle liste
                  Expanded(
                    child: filteredLists.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.bookmarks_outlined,
                                    size: 56,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    allLists.isEmpty
                                        ? 'Nessuna lista di lettura creata'
                                        : 'Nessuna lista corrisponde ai filtri',
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    allLists.isEmpty
                                        ? 'Organizza i tuoi libri in raccolte tematiche, sfide o saghe.'
                                        : 'Prova a cambiare filtro o testo di ricerca.',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                            itemCount: filteredLists.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final list = filteredLists[index];
                              final count = list.id != null
                                  ? listsProvider.countItemsInList(list.id!)
                                  : 0;

                              return _ReadingListCard(
                                readingList: list,
                                itemCount: count,
                                onTap: () {
                                  if (list.id == null) return;
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          ListDetailScreen(listId: list.id!),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                  ),
                ] else ...[
                  // Chip filtro sezione Consigliati (Tutti / Per genere / Studio & Esami)
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        for (final filter in const [
                          'Tutti',
                          'Per genere',
                          'Studio / Esami',
                        ]) ...[
                          FilterChip(
                            label: Text(filter),
                            selected: _recommendationFilter == filter,
                            onSelected: (_) =>
                                setState(() => _recommendationFilter = filter),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Lista consigli automatici
                  Expanded(
                    child: filteredRecommendations.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                'Hai già aggiunto tutti i titoli consigliati per questa categoria!',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                            itemCount: filteredRecommendations.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final rec = filteredRecommendations[index];
                              return _RecommendationCard(
                                recommendation: rec,
                                onAdd: () => _addRecommendedToLibrary(rec),
                              );
                            },
                          ),
                  ),
                ],
              ],
            ),
      floatingActionButton: _selectedTab == 0
          ? FloatingActionButton.extended(
              onPressed: () => showListFormDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Nuova lista'),
            )
          : null,
    );
  }

  /// Genera raccomandazioni dinamiche classificate per Genere e Studio/Esami
  /// escludendo i libri già presenti nella libreria dell'utente.
  List<_RecommendedBook> _buildRecommendations(List<ReadingItem> libraryItems) {
    final existingTitles = libraryItems
        .map((e) => e.title.trim().toLowerCase())
        .toSet();

    // Analizza le categorie e gli autori più presenti in libreria
    final categoryWeights = <String, int>{};
    final authorWeights = <String, int>{};

    for (final item in libraryItems) {
      final cat = (item.categoryName ?? '').trim().toLowerCase();
      if (cat.isNotEmpty) {
        categoryWeights[cat] = (categoryWeights[cat] ?? 0) + (item.rating >= 4 ? 2 : 1);
      }
      final author = (item.authorName ?? '').trim().toLowerCase();
      if (author.isNotEmpty) {
        authorWeights[author] = (authorWeights[author] ?? 0) + 1;
      }
    }

    final available = _catalog
        .where((book) => !existingTitles.contains(book.title.trim().toLowerCase()))
        .toList();

    // Calcola un punteggio di affinità per ordinare prima i più rilevanti
    int scoreOf(_RecommendedBook book) {
      int score = 0;
      final catKey = book.category.toLowerCase();
      final authorKey = book.author.toLowerCase();

      for (final entry in categoryWeights.entries) {
        if (catKey.contains(entry.key) || entry.key.contains(catKey)) {
          score += entry.value * 10;
        }
      }
      if (authorWeights.containsKey(authorKey)) {
        score += authorWeights[authorKey]! * 15;
      }
      for (final tag in book.matchKeywords) {
        if (categoryWeights.keys.any((c) => c.contains(tag)) ||
            libraryItems.any((i) =>
                i.title.toLowerCase().contains(tag) ||
                (i.notes?.toLowerCase().contains(tag) ?? false))) {
          score += 6;
        }
      }
      return score;
    }

    available.sort((a, b) => scoreOf(b).compareTo(scoreOf(a)));
    return available;
  }

  static const List<_RecommendedBook> _catalog = [
    // --- CLASSIFICATI PER GENERE ---
    _RecommendedBook(
      title: 'Dune',
      author: 'Frank Herbert',
      category: 'Fantascienza',
      type: 'Libro',
      year: 1965,
      pages: 612,
      isStudy: false,
      matchKeywords: ['fantascienza', 'sci-fi', 'spazio', 'futuro', 'asimov'],
      reason: 'Consigliato per genere Fantascienza e grandi saghe',
    ),
    _RecommendedBook(
      title: 'Fondazione',
      author: 'Isaac Asimov',
      category: 'Fantascienza',
      type: 'Libro',
      year: 1951,
      pages: 272,
      isStudy: false,
      matchKeywords: ['fantascienza', 'sci-fi', 'robot', 'futuro', 'herbert'],
      reason: 'Consigliato per genere Fantascienza classica',
    ),
    _RecommendedBook(
      title: 'Il nome della rosa',
      author: 'Umberto Eco',
      category: 'Giallo storico',
      type: 'Libro',
      year: 1980,
      pages: 536,
      isStudy: false,
      matchKeywords: ['giallo', 'thriller', 'storico', 'mistero', 'classici'],
      reason: 'Consigliato per genere Giallo / Mistero e Narrativa italiana',
    ),
    _RecommendedBook(
      title: 'Dieci piccoli indiani',
      author: 'Agatha Christie',
      category: 'Giallo',
      type: 'Libro',
      year: 1939,
      pages: 238,
      isStudy: false,
      matchKeywords: ['giallo', 'thriller', 'poliziesco', 'mistero'],
      reason: 'Consigliato per genere Giallo e Thriller',
    ),
    _RecommendedBook(
      title: 'Il Signore degli Anelli',
      author: 'J.R.R. Tolkien',
      category: 'Fantasy',
      type: 'Libro',
      year: 1954,
      pages: 1248,
      isStudy: false,
      matchKeywords: ['fantasy', 'avventura', 'magia', 'hobbit', 'martin'],
      reason: 'Consigliato per genere Fantasy epico',
    ),
    _RecommendedBook(
      title: '1984',
      author: 'George Orwell',
      category: 'Distopia',
      type: 'Libro',
      year: 1949,
      pages: 328,
      isStudy: false,
      matchKeywords: ['distopia', 'classici', 'narrativa', 'politica', 'orwell'],
      reason: 'Consigliato per genere Distopia e Classici moderni',
    ),
    _RecommendedBook(
      title: 'Sapiens. Da animali a dèi',
      author: 'Yuval Noah Harari',
      category: 'Saggistica',
      type: 'Saggio',
      year: 2011,
      pages: 544,
      isStudy: false,
      matchKeywords: ['saggistica', 'storia', 'scienza', 'società', 'filosofia'],
      reason: 'Consigliato per genere Saggistica e divulgazione',
    ),
    _RecommendedBook(
      title: 'Atomic Habits',
      author: 'James Clear',
      category: 'Crescita personale',
      type: 'Saggio',
      year: 2018,
      pages: 320,
      isStudy: false,
      matchKeywords: ['crescita', 'produttività', 'psicologia', 'saggistica'],
      reason: 'Consigliato per genere Crescita personale e metodo',
    ),

    // --- CLASSIFICATI PER STUDIO / ESAMI ---
    _RecommendedBook(
      title: 'Clean Code',
      author: 'Robert C. Martin',
      category: 'Informatica e Programmazione',
      type: 'Saggio',
      year: 2008,
      pages: 464,
      isStudy: true,
      matchKeywords: ['informatica', 'programmazione', 'java', 'python', 'software', 'c'],
      reason: 'Studio / Esami: Ingegneria del Software e buona programmazione',
    ),
    _RecommendedBook(
      title: 'Algoritmi e Strutture Dati',
      author: 'Thomas H. Cormen',
      category: 'Informatica e Programmazione',
      type: 'Saggio',
      year: 2009,
      pages: 1312,
      isStudy: true,
      matchKeywords: ['algoritmi', 'informatica', 'strutture dati', 'programmazione', 'c'],
      reason: 'Studio / Esami: Fondamenti di Algoritmi e Strutture Dati',
    ),
    _RecommendedBook(
      title: 'Sistemi di Basi di Dati',
      author: 'Ramez Elmasri',
      category: 'Basi di Dati',
      type: 'Saggio',
      year: 2016,
      pages: 928,
      isStudy: true,
      matchKeywords: ['database', 'basi di dati', 'sql', 'modello er', 'normalizzazione'],
      reason: 'Studio / Esami: Progettazione ER, SQL e Normalizzazione',
    ),
    _RecommendedBook(
      title: 'Fondamenti di Controlli Automatici',
      author: 'Paolo Bolzern',
      category: 'Controlli Automatici',
      type: 'Saggio',
      year: 2015,
      pages: 560,
      isStudy: true,
      matchKeywords: ['controlli', 'automatica', 'laplace', 'bode', 'sistemi'],
      reason: 'Studio / Esami: Analisi dei sistemi, Laplace e diagrammi di Bode',
    ),
    _RecommendedBook(
      title: 'Sensori e Trasduttori per l’Automazione',
      author: 'Jacob Fraden',
      category: 'Elettronica e Misure',
      type: 'Saggio',
      year: 2016,
      pages: 758,
      isStudy: true,
      matchKeywords: ['sensori', 'elettronica', 'circuiti', 'misure', 'esp32'],
      reason: 'Studio / Esami: Sensori resistivi/capacitivi e condizionamento segnali',
    ),
    _RecommendedBook(
      title: 'Fisica 2: Elettromagnetismo e Ottica',
      author: 'Paolo Mazzoldi',
      category: 'Fisica e Matematica',
      type: 'Saggio',
      year: 2003,
      pages: 640,
      isStudy: true,
      matchKeywords: ['fisica', 'elettromagnetismo', 'coulomb', 'matematica'],
      reason: 'Studio / Esami: Elettrostatica, legge di Coulomb e circuiti',
    ),
  ];
}

class _RecommendedBook {
  final String title;
  final String author;
  final String category;
  final String type;
  final int year;
  final int pages;
  final bool isStudy;
  final List<String> matchKeywords;
  final String reason;

  const _RecommendedBook({
    required this.title,
    required this.author,
    required this.category,
    required this.type,
    required this.year,
    required this.pages,
    required this.isStudy,
    required this.matchKeywords,
    required this.reason,
  });
}

class _RecommendationCard extends StatelessWidget {
  final _RecommendedBook recommendation;
  final VoidCallback onAdd;

  const _RecommendationCard({
    required this.recommendation,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isStudy = recommendation.isStudy;
    final badgeColor = isStudy ? Colors.indigo : theme.colorScheme.primary;

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isStudy
                            ? Icons.school_outlined
                            : Icons.category_outlined,
                        size: 14,
                        color: badgeColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isStudy ? 'Studio / Esami' : 'Per genere',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: badgeColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    recommendation.category,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              recommendation.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${recommendation.author} · ${recommendation.year} · ${recommendation.pages} pag.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              recommendation.reason,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Aggiungi alla libreria'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadingListCard extends StatelessWidget {
  final ReadingList readingList;
  final int itemCount;
  final VoidCallback onTap;

  const _ReadingListCard({
    required this.readingList,
    required this.itemCount,
    required this.onTap,
  });

  Color _statusColor(BuildContext context) {
    switch (readingList.status) {
      case 'Completata':
        return Colors.green;
      case 'Da leggere':
        return Colors.orange;
      default:
        return Theme.of(context).colorScheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final badgeColor = _statusColor(context);

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      readingList.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      readingList.status,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: badgeColor,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
              if (readingList.description != null &&
                  readingList.description!.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  readingList.description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    size: 16,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    itemCount == 1 ? '1 contenuto' : '$itemCount contenuti',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dialog riutilizzabile sia per creare una nuova lista sia per modificarne una esistente
Future<void> showListFormDialog(
  BuildContext context, {
  ReadingList? existingList,
}) async {
  final formKey = GlobalKey<FormState>();
  final nameController =
      TextEditingController(text: existingList?.name ?? '');
  final descriptionController =
      TextEditingController(text: existingList?.description ?? '');
  final notesController =
      TextEditingController(text: existingList?.notes ?? '');
  String selectedStatus = existingList?.status ?? 'Attiva';

  const statuses = ['Attiva', 'Completata', 'Da leggere'];

  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Text(
              existingList == null ? 'Nuova lista' : 'Modifica lista',
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Nome lista *',
                        hintText: 'Es. Classici da recuperare',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Inserisci il nome della lista';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: statuses.contains(selectedStatus)
                          ? selectedStatus
                          : 'Attiva',
                      decoration: const InputDecoration(
                        labelText: 'Stato',
                        border: OutlineInputBorder(),
                      ),
                      items: statuses
                          .map((s) => DropdownMenuItem(
                                value: s,
                                child: Text(s),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedStatus = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descriptionController,
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Descrizione (opzionale)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: notesController,
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Note personali (opzionale)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Annulla'),
              ),
              FilledButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;

                  final provider = context.read<ListsProvider>();
                  final desc = descriptionController.text.trim();
                  final notes = notesController.text.trim();

                  final listData = ReadingList(
                    id: existingList?.id,
                    name: nameController.text.trim(),
                    description: desc.isEmpty ? null : desc,
                    status: selectedStatus,
                    notes: notes.isEmpty ? null : notes,
                  );

                  if (existingList == null) {
                    await provider.addList(listData);
                  } else {
                    await provider.updateList(listData);
                  }

                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext);
                  }
                },
                child: Text(existingList == null ? 'Crea' : 'Salva'),
              ),
            ],
          );
        },
      );
    },
  );
}