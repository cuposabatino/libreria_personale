import 'package:material_ui/material_ui.dart';
import '../database/database_helper.dart';
import '../models/author.dart';
import '../models/category.dart';
import '../models/reading_item.dart';

class LibraryProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  List<ReadingItem> _items = [];
  List<Author> _authors = [];
  List<Category> _categories = [];
  bool _isLoading = false;
  bool _onlyFavorites = false;
  bool get onlyFavorites => _onlyFavorites;

  void setOnlyFavorites(bool value) {
    _onlyFavorites = value;
    notifyListeners();
  }

  // Stato ricerca, filtri e ordinamento
  String _searchQuery = '';
  String? _selectedStatus; // 'Da leggere', 'In lettura', 'Letto'
  int? _selectedCategoryId;
  int? _selectedAuthorId;
  String? _selectedType; // 'Libro', 'Fumetto', 'Articolo', 'Saggio'
  double _minRating = 0.0;
  String _sortBy = 'recent'; // 'recent', 'title', 'rating'
  int? _selectedListId;
  String _noteKeyword = '';
  DateTime? _completedFrom;
  DateTime? _completedTo;

  // Getter base
  bool get isLoading => _isLoading;
  List<ReadingItem> get allItems => List.unmodifiable(_items);
  List<Author> get authors => List.unmodifiable(_authors);
  List<Category> get categories => List.unmodifiable(_categories);
  int? get selectedListId => _selectedListId;
  String get noteKeyword => _noteKeyword;
  DateTime? get completedFrom => _completedFrom;
  DateTime? get completedTo => _completedTo;

  // Getter filtri attivi
  String get searchQuery => _searchQuery;
  String? get selectedStatus => _selectedStatus;
  int? get selectedCategoryId => _selectedCategoryId;
  int? get selectedAuthorId => _selectedAuthorId;
  String? get selectedType => _selectedType;
  double get minRating => _minRating;
  String get sortBy => _sortBy;

  void setListFilter(int? listId) {
    _selectedListId = listId;
    notifyListeners();
  }

  void setNoteKeyword(String value) {
    _noteKeyword = value;
    notifyListeners();
  }

  void setCompletedPeriod(DateTime? from, DateTime? to) {
    _completedFrom = from;
    _completedTo = to;
    notifyListeners();
  }

  bool get hasActiveFilters =>
      _selectedStatus != null ||
      _selectedCategoryId != null ||
      _selectedAuthorId != null ||
      _selectedType != null ||
      _minRating > 0.0 ||
      _onlyFavorites || 
      _selectedListId != null ||
      _noteKeyword.trim().isNotEmpty ||
      _completedFrom != null ||
      _completedTo != null;

  /// Restituisce la lista filtrata e ordinata in tempo reale

List<ReadingItem> get filteredItems {
    final q = _searchQuery.trim().toLowerCase();

    final result = _items.where((item) {
      final matchesSearch = q.isEmpty ||
          item.title.toLowerCase().contains(q) ||
          (item.authorName?.toLowerCase().contains(q) ?? false) ||
          (item.categoryName?.toLowerCase().contains(q) ?? false) ||
          item.type.toLowerCase().contains(q);

      final matchesStatus =
          _selectedStatus == null || item.status == _selectedStatus;

      final matchesCategory =
          _selectedCategoryId == null || item.categoryId == _selectedCategoryId;

      final matchesAuthor =
          _selectedAuthorId == null || item.authorId == _selectedAuthorId;

      final matchesType =
          _selectedType == null || item.type == _selectedType;

      final matchesRating = item.rating >= _minRating;

      bool matchesCompletedPeriod = true;
      if (_completedFrom != null || _completedTo != null) {
        if (item.status != 'Letto' ||
            item.completedAt == null ||
            item.completedAt!.trim().isEmpty) {
          matchesCompletedPeriod = false;
        } else {
          final parsed = DateTime.tryParse(item.completedAt!.trim());
          if (parsed == null) {
            matchesCompletedPeriod = false;
          } else {
            final itemDate = DateTime(parsed.year, parsed.month, parsed.day);
            if (_completedFrom != null) {
              final fromDate = DateTime(
                _completedFrom!.year,
                _completedFrom!.month,
                _completedFrom!.day,
              );
              if (itemDate.isBefore(fromDate)) matchesCompletedPeriod = false;
            }
            if (_completedTo != null) {
              final toDate = DateTime(
                _completedTo!.year,
                _completedTo!.month,
                _completedTo!.day,
              );
              if (itemDate.isAfter(toDate)) matchesCompletedPeriod = false;
            }
          }
        }
      }

      return matchesSearch &&
          matchesStatus &&
          matchesCategory &&
          matchesAuthor &&
          matchesType &&
          matchesRating &&
          matchesCompletedPeriod;
    }).toList();

    int statusPriority(String status) {
      switch (status) {
        case 'In lettura':
          return 0; // In alto
        case 'Da leggere':
          return 1; // Al centro
        case 'Letto':
        default:
          return 2; // In basso
      }
    }

    switch (_sortBy) {
      case 'title':
        result.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        break;
      case 'rating':
        result.sort((a, b) => b.rating.compareTo(a.rating));
        break;
      case 'recent':
      default:
        result.sort((a, b) {
          final statusCmp =
              statusPriority(a.status).compareTo(statusPriority(b.status));
          if (statusCmp != 0) return statusCmp;
          return (b.id ?? 0).compareTo(a.id ?? 0);
        });
        break;
    }

    return result;
  }

  // =========================================================
  // CARICAMENTO DATI
  // =========================================================

  Future<void> loadAll() async {
    _isLoading = true;
    notifyListeners();

    await Future.wait([
      loadAuthors(notify: false),
      loadCategories(notify: false),
      loadItems(notify: false),
    ]);

    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadItems({bool notify = true}) async {
    await _dbHelper.syncGenres();
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('''
      SELECT 
        i.*, 
        a.name AS author_name, 
        c.name AS category_name
      FROM items i
      LEFT JOIN authors a ON i.author_id = a.id
      LEFT JOIN categories c ON i.category_id = c.id
      ORDER BY i.created_at DESC, i.id DESC
    ''');

    _items = rows.map((row) => ReadingItem.fromMap(row)).toList();
    if (notify) notifyListeners();
  }

  Future<void> loadAuthors({bool notify = true}) async {
    final db = await _dbHelper.database;
    final rows = await db.query('authors', orderBy: 'name ASC');
    _authors = rows.map((row) => Author.fromMap(row)).toList();
    if (notify) notifyListeners();
  }

  Future<void> loadCategories({bool notify = true}) async {
    final db = await _dbHelper.database;
    final rows = await db.query('categories', orderBy: 'name ASC');
    _categories = rows.map((row) => Category.fromMap(row)).toList();
    if (notify) notifyListeners();
  }

  // =========================================================
  // CRUD CONTENUTI (ITEMS)
  // =========================================================

  Future<int> addItem(ReadingItem item) async {
    final db = await _dbHelper.database;
    final id = await db.insert('items', item.toMap()..remove('id'));
    await loadItems();
    return id;
  }

  Future<void> updateItem(ReadingItem item) async {
    if (item.id == null) return;
    final db = await _dbHelper.database;
    await db.update(
      'items',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
    await loadItems();
  }

  Future<void> deleteItem(int id) async {
    final db = await _dbHelper.database;
    await db.delete('items', where: 'id = ?', whereArgs: [id]);
    await loadItems();
  }

  // =========================================================
  // CRUD AUTORI
  // =========================================================

  Future<int> addAuthor(Author author) async {
    final db = await _dbHelper.database;
    final id = await db.insert('authors', author.toMap()..remove('id'));
    await loadAuthors();
    return id;
  }

  Future<void> updateAuthor(Author author) async {
    if (author.id == null) return;
    final db = await _dbHelper.database;
    await db.update(
      'authors',
      author.toMap(),
      where: 'id = ?',
      whereArgs: [author.id],
    );
    await loadAuthors(notify: false);
    await loadItems(); // Aggiorna eventuali authorName nella lista libri
  }

  Future<void> deleteAuthor(int id) async {
    final db = await _dbHelper.database;
    await db.delete('authors', where: 'id = ?', whereArgs: [id]);
    if (_selectedAuthorId == id) _selectedAuthorId = null;
    await loadAuthors(notify: false);
    await loadItems();
  }

  int countItemsByAuthor(int authorId) {
    return _items.where((item) => item.authorId == authorId).length;
  }

  // =========================================================
  // CRUD CATEGORIE
  // =========================================================

  Future<int> addCategory(Category category) async {
    final db = await _dbHelper.database;
    final id = await db.insert('categories', category.toMap()..remove('id'));
    await loadCategories();
    return id;
  }

  Future<void> updateCategory(Category category) async {
    if (category.id == null) return;
    final db = await _dbHelper.database;
    await db.update(
      'categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
    await loadCategories(notify: false);
    await loadItems();
  }

  Future<void> deleteCategory(int id) async {
    final db = await _dbHelper.database;
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
    if (_selectedCategoryId == id) _selectedCategoryId = null;
    await loadCategories(notify: false);
    await loadItems();
  }

  int countItemsByCategory(int categoryId) {
    return _items.where((item) => item.categoryId == categoryId).length;
  }

  // =========================================================
  // RICERCA, FILTRI E ORDINAMENTO
  // =========================================================

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setStatusFilter(String? status) {
    _selectedStatus = status;
    notifyListeners();
  }

  void setCategoryFilter(int? categoryId) {
    _selectedCategoryId = categoryId;
    notifyListeners();
  }

  void setAuthorFilter(int? authorId) {
    _selectedAuthorId = authorId;
    notifyListeners();
  }

  void setTypeFilter(String? type) {
    _selectedType = type;
    notifyListeners();
  }

  void setMinRating(double rating) {
    _minRating = rating;
    notifyListeners();
  }

  void setSortBy(String sortBy) {
    _sortBy = sortBy;
    notifyListeners();
  }

  void clearFilters() {
    _selectedStatus = null;
    _selectedCategoryId = null;
    _selectedAuthorId = null;
    _selectedType = null;
    _minRating = 0.0;
    _onlyFavorites = false;
    _selectedListId = null;
    _noteKeyword = '';
    _completedFrom = null;
    _completedTo = null;
    notifyListeners();
  }
}