import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../database/database_helper.dart';
import '../../models/entry.dart';
import '../../models/reading_item.dart';
import '../../models/reading_session.dart';
import '../../providers/journal_provider.dart';
import '../../providers/library_provider.dart';
import '../library/item_detail_screen.dart';

class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<List<ReadingItem>> _fetchAllItems() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery('''
      SELECT i.*, a.name AS author_name, c.name AS category_name
      FROM items i
      LEFT JOIN authors a ON i.author_id = a.id
      LEFT JOIN categories c ON i.category_id = c.id
      ORDER BY i.title ASC
    ''');
    return rows.map((row) => ReadingItem.fromMap(row)).toList();
  }

  String _todayIso() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatDate(String isoDate) {
    final parts = isoDate.split('-');
    if (parts.length == 3) {
      return '${parts[2]}/${parts[1]}/${parts[0]}';
    }
    return isoDate;
  }


  Color _entryTypeColor(String entryType) {
    switch (entryType) {
      case 'Citazione':
        return Colors.deepPurple;
      case 'Recensione':
        return Colors.teal;
      case 'Nota':
      default:
        return Colors.amber.shade800;
    }
  }

  // =========================================================
  // DIALOG NUOVA / MODIFICA SESSIONE DI LETTURA
  // =========================================================

  Future<void> _showSessionDialog({ReadingSession? existingSession}) async {
    final items = await _fetchAllItems();
    if (!mounted) return;

    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Aggiungi prima almeno un libro nella Libreria per registrare una sessione.',
          ),
        ),
      );
      return;
    }

    final formKey = GlobalKey<FormState>();
    int selectedItemId = existingSession?.itemId ??
        items
            .firstWhere(
              (i) => i.status == 'In lettura',
              orElse: () => items.first,
            )
            .id!;

    final dateController = TextEditingController(
      text: existingSession?.date ?? _todayIso(),
    );
    final pagesController = TextEditingController(
      text: existingSession != null && existingSession.pagesRead > 0
          ? existingSession.pagesRead.toString()
          : '',
    );
    final minutesController = TextEditingController(
      text: existingSession != null && existingSession.durationMinutes > 0
          ? existingSession.durationMinutes.toString()
          : '',
    );
    final notesController = TextEditingController(
      text: existingSession?.notes ?? '',
    );
    int? partialRating = existingSession?.partialRating;
    bool updateItemProgress = existingSession == null;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                existingSession == null
                    ? 'Nuova sessione di lettura'
                    : 'Modifica sessione',
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<int>(
                        initialValue: items.any((i) => i.id == selectedItemId)
                            ? selectedItemId
                            : items.first.id!,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Libro / Contenuto *',
                          border: OutlineInputBorder(),
                        ),
                        items: items
                            .where((i) => i.id != null)
                            .map(
                              (item) => DropdownMenuItem<int>(
                                value: item.id!,
                                child: Text(
                                  item.title,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: existingSession != null
                            ? null
                            : (val) {
                                if (val != null) {
                                  setDialogState(() => selectedItemId = val);
                                }
                              },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: dateController,
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: 'Data sessione',
                          suffixIcon: Icon(Icons.calendar_today_outlined),
                          border: OutlineInputBorder(),
                        ),
                        onTap: () async {
                          final initial =
                              DateTime.tryParse(dateController.text) ??
                                  DateTime.now();
                          final picked = await showDatePicker(
                            context: dialogContext,
                            initialDate: initial,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) {
                            final y = picked.year.toString().padLeft(4, '0');
                            final m = picked.month.toString().padLeft(2, '0');
                            final d = picked.day.toString().padLeft(2, '0');
                            setDialogState(() {
                              dateController.text = '$y-$m-$d';
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: pagesController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Pagine lette',
                                border: OutlineInputBorder(),
                              ),
                              validator: (val) {
                                final pages =
                                    int.tryParse((val ?? '').trim()) ?? 0;
                                final mins = int.tryParse(
                                      minutesController.text.trim(),
                                    ) ??
                                    0;
                                if (pages <= 0 && mins <= 0) {
                                  return 'Inserisci pagine o min';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: minutesController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Durata (min)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int?>(
                        initialValue: partialRating,
                        decoration: const InputDecoration(
                          labelText: 'Valutazione parziale (opzionale)',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem<int?>(
                            value: null,
                            child: Text('Nessuna valutazione'),
                          ),
                          DropdownMenuItem<int?>(value: 1, child: Text('1 ★')),
                          DropdownMenuItem<int?>(value: 2, child: Text('2 ★★')),
                          DropdownMenuItem<int?>(value: 3, child: Text('3 ★★★')),
                          DropdownMenuItem<int?>(value: 4, child: Text('4 ★★★★')),
                          DropdownMenuItem<int?>(value: 5, child: Text('5 ★★★★★')),
                        ],
                        onChanged: (val) =>
                            setDialogState(() => partialRating = val),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: notesController,
                        textCapitalization: TextCapitalization.sentences,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Appunti della sessione (opzionale)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      if (existingSession == null) ...[
                        const SizedBox(height: 8),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: updateItemProgress,
                          title: const Text(
                            'Aggiorna automaticamente le pagine lette del libro',
                            style: TextStyle(fontSize: 13),
                          ),
                          onChanged: (val) => setDialogState(
                            () => updateItemProgress = val ?? true,
                          ),
                        ),
                      ],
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

                    final journalProv = context.read<JournalProvider>();
                    final libraryProv = context.read<LibraryProvider>();

                    final pages =
                        int.tryParse(pagesController.text.trim()) ?? 0;
                    final minutes =
                        int.tryParse(minutesController.text.trim()) ?? 0;
                    final notes = notesController.text.trim();

                    final session = ReadingSession(
                      id: existingSession?.id,
                      itemId: selectedItemId,
                      date: dateController.text.trim(),
                      pagesRead: pages,
                      durationMinutes: minutes,
                      notes: notes.isEmpty ? null : notes,
                      partialRating: partialRating,
                    );

                    if (existingSession == null) {
                      await journalProv.addSession(
                        session,
                        updateItemProgress: updateItemProgress,
                      );
                      if (updateItemProgress) {
                        await libraryProv.loadItems();
                      }
                    } else {
                      await journalProv.updateSession(session);
                    }

                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
                  },
                  child: Text(existingSession == null ? 'Registra' : 'Salva'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // =========================================================
  // DIALOG NUOVA / MODIFICA NOTA, CITAZIONE O RECENSIONE
  // =========================================================


Future<void> _showEntryDialog({Entry? existingEntry}) async {
    final items = await _fetchAllItems();
    if (!mounted) return;

    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Aggiungi prima almeno un libro nella Libreria per scrivere una nota.',
          ),
        ),
      );
      return;
    }

    final formKey = GlobalKey<FormState>();
    int selectedItemId = existingEntry?.itemId ??
        items
            .firstWhere(
              (i) => i.status == 'In lettura',
              orElse: () => items.first,
            )
            .id!;
    String entryType = existingEntry?.entryType ?? 'Nota';

    final initialItem = items.firstWhere(
      (i) => i.id == selectedItemId,
      orElse: () => items.first,
    );
    String reviewStatus =
        initialItem.status == 'Letto' ? 'Completata' : 'In corso';

    final contentController =
        TextEditingController(text: existingEntry?.content ?? '');
    final pageController = TextEditingController(
      text: existingEntry?.pageNumber?.toString() ?? '',
    );
    final tagsController =
        TextEditingController(text: existingEntry?.tags ?? '');
    bool isFavorite = existingEntry?.isFavorite ?? false;

    const entryTypes = ['Nota', 'Citazione', 'Recensione'];
    const reviewStatuses = ['In corso', 'Completata'];

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                existingEntry == null ? 'Nuova voce diario' : 'Modifica voce',
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<int>(
                        initialValue: items.any((i) => i.id == selectedItemId)
                            ? selectedItemId
                            : items.first.id!,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Libro / Contenuto *',
                          border: OutlineInputBorder(),
                        ),
                        items: items
                            .where((i) => i.id != null)
                            .map(
                              (item) => DropdownMenuItem<int>(
                                value: item.id!,
                                child: Text(
                                  item.title,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: existingEntry != null
                            ? null
                            : (val) {
                                if (val != null) {
                                  final pickedItem = items.firstWhere(
                                    (i) => i.id == val,
                                    orElse: () => items.first,
                                  );
                                  setDialogState(() {
                                    selectedItemId = val;
                                    reviewStatus = pickedItem.status == 'Letto'
                                        ? 'Completata'
                                        : 'In corso';
                                  });
                                }
                              },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: entryTypes.contains(entryType)
                            ? entryType
                            : 'Nota',
                        decoration: const InputDecoration(
                          labelText: 'Tipologia',
                          border: OutlineInputBorder(),
                        ),
                        items: entryTypes
                            .map(
                              (t) => DropdownMenuItem(
                                value: t,
                                child: Text(t),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => entryType = val);
                          }
                        },
                      ),
                      if (entryType == 'Recensione') ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: reviewStatus,
                          decoration: const InputDecoration(
                            labelText: 'Stato',
                            prefixIcon: Icon(Icons.flag_outlined),
                            border: OutlineInputBorder(),
                          ),
                          items: reviewStatuses
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(s),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => reviewStatus = val);
                            }
                          },
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: contentController,
                        textCapitalization: TextCapitalization.sentences,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Testo *',
                          hintText: 'Scrivi qui nota, citazione o recensione...',
                          border: OutlineInputBorder(),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Inserisci il testo';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: pageController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Pagina',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: tagsController,
                              decoration: const InputDecoration(
                                labelText: 'Tag (virgola)',
                                hintText: 'es. filosofia, finale',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: isFavorite,
                        title: const Text('Segna come preferita'),
                        onChanged: (val) =>
                            setDialogState(() => isFavorite = val ?? false),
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

                    final journalProv = context.read<JournalProvider>();
                    final libraryProv = context.read<LibraryProvider>();
                    final pageNum = int.tryParse(pageController.text.trim());
                    final tags = tagsController.text.trim();

                    final entry = Entry(
                      id: existingEntry?.id,
                      itemId: selectedItemId,
                      entryType: entryType,
                      content: contentController.text.trim(),
                      pageNumber: pageNum,
                      tags: tags.isEmpty ? null : tags,
                      date: existingEntry?.date ?? _todayIso(),
                      isFavorite: isFavorite,
                    );

                    if (existingEntry == null) {
                      await journalProv.addEntry(entry);
                    } else {
                      await journalProv.updateEntry(entry);
                    }

                    // Se è una Recensione, sincronizza lo stato del libro in Libreria
                    if (entryType == 'Recensione') {
                      final targetItem = items.firstWhere(
                        (i) => i.id == selectedItemId,
                        orElse: () => items.first,
                      );
                      final isCompleted = reviewStatus == 'Completata';
                      final newStatus =
                          isCompleted ? 'Letto' : 'In lettura';
                      final updatedItem = targetItem.copyWith(
                        status: newStatus,
                        currentPage:
                            isCompleted && targetItem.totalPages > 0
                                ? targetItem.totalPages
                                : targetItem.currentPage,
                        completedAt: isCompleted
                            ? (targetItem.completedAt ?? _todayIso())
                            : null,
                      );
                      await libraryProv.updateItem(updatedItem);
                    }

                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
                  },
                  child: Text(existingEntry == null ? 'Salva' : 'Aggiorna'),
                ),
              ],
            );
          },
        );
      },
    );
  }




  @override
  Widget build(BuildContext context) {
    final journalProvider = context.watch<JournalProvider>();
    final isSessionsTab = _tabController.index == 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Diario di lettura'),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              icon: const Icon(Icons.history_edu_outlined),
              text: 'Sessioni (${journalProvider.sessions.length})',
            ),
            Tab(
              icon: const Icon(Icons.format_quote_outlined),
              text: 'Note & Citazioni (${journalProvider.allEntries.length})',
            ),
          ],
        ),
      ),
      body: journalProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildSessionsTab(journalProvider),
                _buildEntriesTab(journalProvider),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (isSessionsTab) {
            _showSessionDialog();
          } else {
            _showEntryDialog();
          }
        },
        icon: const Icon(Icons.add),
        label: Text(isSessionsTab ? 'Nuova sessione' : 'Nuova nota'),
      ),
    );
  }

  // =========================================================
  // VISTA 1: SESSIONI DI LETTURA
  // =========================================================

  Widget _buildSessionsTab(JournalProvider provider) {
    final sessions = provider.sessions;

    if (sessions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.auto_stories_outlined,
                size: 56,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                'Nessuna sessione registrata',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Tieni traccia delle pagine lette e del tempo dedicato ogni giorno.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      itemCount: sessions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final session = sessions[index];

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
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ItemDetailScreen(itemId: session.itemId),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          session.itemTitle ?? 'Contenuto #${session.itemId}',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (action) async {
                          if (action == 'edit') {
                            _showSessionDialog(existingSession: session);
                          } else if (action == 'delete' && session.id != null) {
                            await provider.deleteSession(session.id!);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'edit',
                            child: Text('Modifica'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Elimina'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      _InfoBadge(
                        icon: Icons.calendar_today_outlined,
                        label: _formatDate(session.date),
                      ),
                
                      if (session.durationMinutes > 0)
                        _InfoBadge(
                          icon: Icons.schedule_outlined,
                          label: '${session.durationMinutes} min',
                        ),
                      if (session.partialRating != null)
                        _InfoBadge(
                          icon: Icons.star_rounded,
                          label: '${session.partialRating}/5',
                        ),
                    ],
                  ),
                  if (session.notes != null &&
                      session.notes!.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      session.notes!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // VISTA 2: NOTE, CITAZIONI E RECENSIONI
  // =========================================================

  Widget _buildEntriesTab(JournalProvider provider) {
    final entries = provider.filteredEntries;
    const types = ['Nota', 'Citazione', 'Recensione'];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: SearchBar(
            controller: _searchController,
            hintText: 'Cerca nel testo, nei tag o per titolo...',
            leading: const Icon(Icons.search),
            trailing: provider.entrySearchQuery.isNotEmpty
                ? [
                    IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        provider.setEntrySearchQuery('');
                      },
                    ),
                  ]
                : null,
            onChanged: provider.setEntrySearchQuery,
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              FilterChip(
                label: const Text('Tutte'),
                selected: provider.selectedEntryType == null,
                onSelected: (_) => provider.setEntryTypeFilter(null),
              ),
              const SizedBox(width: 8),
              ...types.map(
                (type) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(type),
                    selected: provider.selectedEntryType == type,
                    onSelected: (_) => provider.setEntryTypeFilter(
                      provider.selectedEntryType == type ? null : type,
                    ),
                  ),
                ),
              ),
              FilterChip(
                avatar: Icon(
                  provider.onlyFavoriteEntries
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  size: 18,
                ),
                label: const Text('Preferiti'),
                selected: provider.onlyFavoriteEntries,
                onSelected: provider.setOnlyFavoriteEntries,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: entries.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      provider.allEntries.isEmpty
                          ? 'Nessuna nota, citazione o recensione salvata.'
                          : 'Nessun risultato per i filtri selezionati.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    final isQuote = entry.entryType == 'Citazione';
                    final typeColor = _entryTypeColor(entry.entryType);
                    final libraryItems = context.watch<LibraryProvider>().allItems;
                    final linkedItem = libraryItems.where((i) => i.id == entry.itemId);
                    final isReviewCompleted = linkedItem.isNotEmpty &&
                        linkedItem.first.status == 'Letto';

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
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  ItemDetailScreen(itemId: entry.itemId),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Chip(
                                    label: Text(
                                      entry.entryType,
                                      style: TextStyle(
                                        color: typeColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    backgroundColor:
                                        typeColor.withValues(alpha: 0.12),
                                    side: BorderSide(
                                      color: typeColor,
                                      width: 1.2,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  if (entry.entryType == 'Recensione') ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: (isReviewCompleted
                                                ? Colors.green
                                                : Colors.orange)
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        isReviewCompleted
                                            ? 'Completata'
                                            : 'In corso',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: isReviewCompleted
                                                  ? Colors.green
                                                  : Colors.orange,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      entry.itemTitle ??
                                          'Contenuto #${entry.itemId}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Preferito',
                                    icon: Icon(
                                      entry.isFavorite
                                          ? Icons.star_rounded
                                          : Icons.star_outline_rounded,
                                      color: entry.isFavorite
                                          ? Colors.amber
                                          : null,
                                    ),
                                    onPressed: () =>
                                        provider.toggleFavoriteEntry(entry),
                                  ),
                                  PopupMenuButton<String>(
                                    onSelected: (action) async {
                                      if (action == 'edit') {
                                        _showEntryDialog(existingEntry: entry);
                                      } else if (action == 'delete' &&
                                          entry.id != null) {
                                        await provider.deleteEntry(entry.id!);
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Modifica'),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Elimina'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                isQuote ? '«${entry.content}»' : entry.content,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyLarge
                                    ?.copyWith(
                                      fontStyle: isQuote
                                          ? FontStyle.italic
                                          : FontStyle.normal,
                                    ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Text(
                                    _formatDate(entry.date),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                  if (entry.pageNumber != null) ...[
                                    const SizedBox(width: 10),
                                    Text(
                                      '• Pag. ${entry.pageNumber}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                  if (entry.tags != null &&
                                      entry.tags!.trim().isNotEmpty) ...[
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        '#${entry.tags!}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                            ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _InfoBadge extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoBadge({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 15,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium,
        ),
      ],
    );
  }
}