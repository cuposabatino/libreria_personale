import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';
import '../../database/database_helper.dart';
import '../../models/author.dart';
import '../../models/category.dart';
import '../../models/reading_item.dart';
import '../../providers/library_provider.dart';
import '../../providers/lists_provider.dart';

class ItemFormScreen extends StatefulWidget {
  final ReadingItem? itemToEdit;

  const ItemFormScreen({super.key, this.itemToEdit});

  @override
  State<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends State<ItemFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _titleController;
  late TextEditingController _yearController;
  late TextEditingController _totalPagesController;
  late TextEditingController _currentPageController;
  late TextEditingController _notesController;

  int? _selectedAuthorId;
  int? _selectedCategoryId;
  String _selectedType = 'Libro';
  String _selectedStatus = 'Da leggere';
  double _rating = 0.0;
  bool _isFavorite = false;

  static const String _favoritesListName = 'Preferiti di sempre';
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
  static const List<String> _statuses = ['Da leggere', 'In lettura', 'Letto'];

  bool get _isEditing => widget.itemToEdit != null;

  @override
  void initState() {
    super.initState();
    final item = widget.itemToEdit;
    _titleController = TextEditingController(text: item?.title ?? '');
    _yearController = TextEditingController(
      text: item?.publicationYear?.toString() ?? '',
    );
    _totalPagesController = TextEditingController(
      text: item != null && item.totalPages > 0 ? item.totalPages.toString() : '',
    );
    _currentPageController = TextEditingController(
      text: item != null && item.currentPage > 0 ? item.currentPage.toString() : '0',
    );
    _notesController = TextEditingController(text: item?.notes ?? '');

    _selectedAuthorId = item?.authorId;
    _selectedCategoryId = item?.categoryId;
    _selectedType = item?.type ?? 'Libro';
    _selectedStatus = item?.status ?? 'Da leggere';
    _rating = item?.rating ?? 0.0;

    if (item?.id != null) {
      _loadInitialFavoriteState(item!.id!);
    }
  }

  Future<void> _loadInitialFavoriteState(int itemId) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery('''
      SELECT 1
      FROM list_items li
      INNER JOIN reading_lists rl ON li.list_id = rl.id
      WHERE li.item_id = ? AND LOWER(rl.name) = LOWER(?)
      LIMIT 1
    ''', [itemId, _favoritesListName]);

    if (mounted && rows.isNotEmpty) {
      setState(() => _isFavorite = true);
    }
  }

  Future<void> _syncFavoriteList(int itemId, bool shouldBeFavorite) async {
    final db = await DatabaseHelper.instance.database;

    // Cerca la lista "Preferiti di sempre"
    final listRows = await db.query(
      'reading_lists',
      where: 'LOWER(name) = LOWER(?)',
      whereArgs: [_favoritesListName],
      limit: 1,
    );

    int? favoritesListId;
    if (listRows.isNotEmpty) {
      favoritesListId = listRows.first['id'] as int;
    } else if (shouldBeFavorite) {
      // Se non esiste ancora nel DB, la crea automaticamente
      favoritesListId = await db.insert('reading_lists', {
        'name': _favoritesListName,
        'description': 'I libri e i contenuti che hai amato di più',
        'status': 'Attiva',
      });
    }

    if (favoritesListId == null) return;

    if (shouldBeFavorite) {
      final posRows = await db.rawQuery(
        'SELECT COALESCE(MAX(position), -1) + 1 AS next_pos FROM list_items WHERE list_id = ?',
        [favoritesListId],
      );
      final nextPos = (posRows.first['next_pos'] as int?) ?? 0;

      await db.insert(
        'list_items',
        {
          'list_id': favoritesListId,
          'item_id': itemId,
          'position': nextPos,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } else {
      await db.delete(
        'list_items',
        where: 'list_id = ? AND item_id = ?',
        whereArgs: [favoritesListId, itemId],
      );
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _yearController.dispose();
    _totalPagesController.dispose();
    _currentPageController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String _todayIso() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  Future<void> _saveForm() async {
    if (!_formKey.currentState!.validate()) return;

    final library = context.read<LibraryProvider>();
    final listsProvider = context.read<ListsProvider>();
    final totalPages = int.tryParse(_totalPagesController.text.trim()) ?? 0;
    var currentPage = int.tryParse(_currentPageController.text.trim()) ?? 0;

    if (_selectedStatus == 'Letto' && totalPages > 0) {
      currentPage = totalPages;
    } else if (totalPages > 0 && currentPage > totalPages) {
      currentPage = totalPages;
    }

    final completedAt = _selectedStatus == 'Letto'
        ? (widget.itemToEdit?.completedAt ?? _todayIso())
        : null;

    final item = ReadingItem(
      id: widget.itemToEdit?.id,
      title: _titleController.text.trim(),
      authorId: _selectedAuthorId,
      categoryId: _selectedCategoryId,
      type: _selectedType,
      publicationYear: int.tryParse(_yearController.text.trim()),
      totalPages: totalPages,
      currentPage: currentPage,
      status: _selectedStatus,
      rating: _rating,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      createdAt: widget.itemToEdit?.createdAt ?? _todayIso(),
      completedAt: completedAt,
    );

    int savedItemId;
    if (_isEditing) {
      await library.updateItem(item);
      savedItemId = item.id!;
    } else {
      savedItemId = await library.addItem(item);
    }

    await _syncFavoriteList(savedItemId, _isFavorite);
    await listsProvider.loadLists();

    if (mounted) {
      Navigator.pop(
        context,
        _isEditing
            ? 'Contenuto "${item.title}" modificato'
            : 'Contenuto "${item.title}" aggiunto alla libreria',
      );
    }
  }

  Future<void> _quickAddAuthor() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuovo autore'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nome e cognome',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Salva'),
          ),
        ],
      ),
    );

    if (name != null && name.isNotEmpty && mounted) {
      final newId = await context.read<LibraryProvider>().addAuthor(
            Author(name: name),
          );
      setState(() => _selectedAuthorId = newId);
    }
  }

  Future<void> _quickAddCategory() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuovo genere'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Nome genere',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Salva'),
          ),
        ],
      ),
    );

    if (name != null && name.isNotEmpty && mounted) {
      final newId = await context.read<LibraryProvider>().addCategory(
            Category(name: name),
          );
      setState(() => _selectedCategoryId = newId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Modifica contenuto' : 'Nuovo contenuto'),
        actions: [
          TextButton.icon(
            onPressed: _saveForm,
            icon: const Icon(Icons.check_rounded),
            label: const Text('Salva'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Titolo
            TextFormField(
              controller: _titleController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Titolo *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.book_outlined),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Inserisci il titolo';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Autore + pulsante aggiunta rapida
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: _selectedAuthorId,
                    decoration: const InputDecoration(
                      labelText: 'Autore',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Nessun autore'),
                      ),
                      ...library.authors.map(
                        (a) => DropdownMenuItem<int?>(
                          value: a.id,
                          child: Text(a.name),
                        ),
                      ),
                    ],
                    onChanged: (val) => setState(() => _selectedAuthorId = val),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Crea nuovo autore',
                  onPressed: _quickAddAuthor,
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Categoria + pulsante aggiunta rapida
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: _selectedCategoryId,
                    decoration: const InputDecoration(
                      labelText: 'Genere',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.label_outline_rounded),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Nessun genere'),
                      ),
                      ...library.categories.map(
                        (c) => DropdownMenuItem<int?>(
                          value: c.id,
                          child: Text(c.name),
                        ),
                      ),
                    ],
                    onChanged: (val) => setState(() => _selectedCategoryId = val),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Crea nuova categoria',
                  onPressed: _quickAddCategory,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Tipologia + Anno di pubblicazione
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedType,
                    decoration: const InputDecoration(
                      labelText: 'Tipologia',
                      border: OutlineInputBorder(),
                    ),
                    items: _types
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedType = val);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _yearController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Anno',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Stato di lettura
            DropdownButtonFormField<String>(
              initialValue: _selectedStatus,
              decoration: const InputDecoration(
                labelText: 'Stato di lettura',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.bookmark_border_rounded),
              ),
              items: _statuses
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedStatus = val);
              },
            ),
            const SizedBox(height: 16),

            // Pagine totali e Pagina attuale
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _totalPagesController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Pagine totali',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _currentPageController,
                    keyboardType: TextInputType.number,
                    enabled: _selectedStatus != 'Letto',
                    decoration: InputDecoration(
                      labelText: _selectedStatus == 'Letto'
                          ? 'Completato'
                          : 'Pagina attuale',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Box Preferiti con cuore
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _isFavorite = !_isFavorite),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: _isFavorite
                      ? Colors.red.withValues(alpha: 0.08)
                      : theme.colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _isFavorite
                        ? Colors.redAccent
                        : theme.colorScheme.outline,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Preferiti',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Aggiungi automaticamente a "$_favoritesListName"',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () =>
                          setState(() => _isFavorite = !_isFavorite),
                      icon: Icon(
                        _isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: _isFavorite
                            ? Colors.red
                            : theme.colorScheme.onSurfaceVariant,
                        size: 28,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Valutazione a stelle
            Text(
              'Valutazione: ${_rating == 0 ? "Nessun voto" : "${_rating.toStringAsFixed(1)} / 5.0 ★"}',
              style: theme.textTheme.titleSmall,
            ),
            Slider(
              value: _rating,
              min: 0,
              max: 5,
              divisions: 10,
              label: _rating.toStringAsFixed(1),
              onChanged: (val) => setState(() => _rating = val),
            ),
            const SizedBox(height: 12),

            // Note personali
            TextFormField(
              controller: _notesController,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Note personali',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),

            FilledButton.icon(
              onPressed: _saveForm,
              icon: const Icon(Icons.save_rounded),
              label: Text(
                _isEditing ? 'Salva modifiche' : 'Aggiungi alla libreria',
              ),
            ),
          ],
        ),
      ),
    );
  }
}