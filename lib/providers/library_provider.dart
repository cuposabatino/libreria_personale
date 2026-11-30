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

  // Stato ricerca, filtri e ordinamento
  String _searchQuery = '';
  String? _selectedStatus; // 'Da leggere', 'In lettura', 'Letto'
  int? _selectedCategoryId;
  int? _selectedAuthorId;
  String? _selectedType; // 'Libro', 'Fumetto', 'Articolo', 'Saggio'
  double _minRating = 0.0;
  String _sortBy = 'recent'; // 'recent', 'title', 'rating'

  // Getter base
  bool get isLoading => _isLoading;
  List<ReadingItem> get allItems => List.unmodifiable(_items);
  List<Author> get authors => List.unmodifiable(_authors);
  List<Category> get categories => List.unmodifiable(_categories);

  // Getter filtri attivi
  String get searchQuery => _searchQuery;
  String? get selectedStatus => _selectedStatus;
  int? get selectedCategoryId => _selectedCategoryId;
  int? get selectedAuthorId => _selectedAuthorId;
  String? get selectedType => _selectedType;
  double get minRating => _minRating;
  String get sortBy => _sortBy;

  bool get hasActiveFilters =>
      _selectedStatus != null ||
      _selectedCategoryId != null ||
      _selectedAuthorId != null ||
      _selectedType != null ||
      _minRating > 0.0;

  /// Restituisce la lista filtrata e ordinata in tempo reale
  List<ReadingItem> get filteredItems {
    final query = _searchQuery.trim().toLowerCase();

    final list = _items.where((item) {
      if (query.isNotEmpty) {
        final matchTitle = item.title.toLowerCase().contains(query);
        final matchAuthor =
            (item.authorName ?? '').toLowerCase().contains(query);
        final matchCategory =
            (item.categoryName ?? '').toLowerCase().contains(query);
        if (!matchTitle && !matchAuthor && !matchCategory) return false;
      }

      if (_selectedStatus != null && item.status != _selectedStatus) {
        return false;
      }
      if (_selectedCategoryId != null &&
          item.categoryId != _selectedCategoryId) {
        return false;
      }
      if (_selectedAuthorId != null && item.authorId != _selectedAuthorId) {
        return false;
      }
      if (_selectedType != null && item.type != _selectedType) {
        return false;
      }
      if (item.rating < _minRating) {
        return false;
      }

      return true;
    }).toList();

    switch (_sortBy) {
      case 'title':
        list.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        break;
      case 'rating':
        list.sort((a, b) => b.rating.compareTo(a.rating));
        break;
      case 'recent':
      default:
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
    }

    return list;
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
    notifyListeners();
  }
}