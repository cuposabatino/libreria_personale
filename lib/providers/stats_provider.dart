import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/reading_goal.dart';

class CategoryStat {
  final String name;
  final int count;
  final String colorHex;

  const CategoryStat({
    required this.name,
    required this.count,
    required this.colorHex,
  });
}

class StatsProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  int _selectedYear = DateTime.now().year;
  bool _isLoading = false;

  ReadingGoal? _currentGoal;
  int _totalItems = 0;
  int _booksCompletedInYear = 0;
  int _pagesReadInYear = 0;
  int _minutesReadInYear = 0;
  double _averageRating = 0.0;

  Map<String, int> _statusCounts = {};
  List<int> _monthlyPages = List.filled(12, 0);
  List<CategoryStat> _categoryStats = [];

  int get selectedYear => _selectedYear;
  bool get isLoading => _isLoading;
  ReadingGoal? get currentGoal => _currentGoal;

  int get totalItems => _totalItems;
  int get booksCompletedInYear => _booksCompletedInYear;
  int get pagesReadInYear => _pagesReadInYear;
  int get minutesReadInYear => _minutesReadInYear;
  double get averageRating => _averageRating;

  Map<String, int> get statusCounts => Map.unmodifiable(_statusCounts);
  List<int> get monthlyPages => List.unmodifiable(_monthlyPages);
  List<CategoryStat> get categoryStats => List.unmodifiable(_categoryStats);

  Future<void> setSelectedYear(int year) async {
    if (_selectedYear == year) return;
    _selectedYear = year;
    await loadStats();
  }

  Future<void> loadStats() async {
    _isLoading = true;
    notifyListeners();

    final db = await _dbHelper.database;
    final yearStr = _selectedYear.toString();

    // 1. Obiettivo dell'anno selezionato
    final goalRows = await db.query(
      'reading_goals',
      where: 'year = ?',
      whereArgs: [_selectedYear],
      limit: 1,
    );
    _currentGoal =
        goalRows.isNotEmpty ? ReadingGoal.fromMap(goalRows.first) : null;

    // 2. Conteggio totale e per stato nella libreria
    final statusRows = await db.rawQuery('''
      SELECT status, COUNT(*) AS total
      FROM items
      GROUP BY status
    ''');
    final newStatusCounts = <String, int>{};
    int total = 0;
    for (final row in statusRows) {
      final status = (row['status'] as String?) ?? 'Da leggere';
      final count = (row['total'] as int?) ?? 0;
      newStatusCounts[status] = count;
      total += count;
    }
    _statusCounts = newStatusCounts;
    _totalItems = total;

    // 3. Valutazione media degli elementi valutati (rating > 0)
    final ratingRows = await db.rawQuery('''
      SELECT AVG(rating) AS avg_rating
      FROM items
      WHERE rating > 0
    ''');
    _averageRating =
        (ratingRows.first['avg_rating'] as num?)?.toDouble() ?? 0.0;

    // 4. Libri completati nell'anno selezionato
    final completedRows = await db.rawQuery('''
      SELECT COUNT(*) AS total
      FROM items
      WHERE status = 'Letto'
        AND completed_at IS NOT NULL
        AND substr(completed_at, 1, 4) = ?
    ''', [yearStr]);
    _booksCompletedInYear = (completedRows.first['total'] as int?) ?? 0;

    // 5. Pagine e minuti letti per mese nell'anno selezionato (dalle sessioni)
    final sessionRows = await db.rawQuery('''
      SELECT 
        substr(date, 6, 2) AS month_str,
        SUM(pages_read) AS total_pages,
        SUM(duration_minutes) AS total_minutes
      FROM reading_sessions
      WHERE substr(date, 1, 4) = ?
      GROUP BY month_str
    ''', [yearStr]);

    final months = List.filled(12, 0);
    int yearPages = 0;
    int yearMinutes = 0;

    for (final row in sessionRows) {
      final monthIndex = (int.tryParse(row['month_str'] as String? ?? '') ?? 0) - 1;
      final pages = (row['total_pages'] as int?) ?? 0;
      final mins = (row['total_minutes'] as int?) ?? 0;
      if (monthIndex >= 0 && monthIndex < 12) {
        months[monthIndex] = pages;
      }
      yearPages += pages;
      yearMinutes += mins;
    }
    _monthlyPages = months;
    _pagesReadInYear = yearPages;
    _minutesReadInYear = yearMinutes;

    // 6. Distribuzione per categoria
    final catRows = await db.rawQuery('''
      SELECT 
        COALESCE(c.name, 'Senza categoria') AS cat_name,
        COALESCE(c.color_hex, '#6750A4') AS color_hex,
        COUNT(i.id) AS total
      FROM items i
      LEFT JOIN categories c ON i.category_id = c.id
      GROUP BY c.id, cat_name, color_hex
      ORDER BY total DESC
    ''');
    _categoryStats = catRows
        .map(
          (r) => CategoryStat(
            name: r['cat_name'] as String,
            count: (r['total'] as int?) ?? 0,
            colorHex: r['color_hex'] as String,
          ),
        )
        .toList();

    _isLoading = false;
    notifyListeners();
  }

  Future<void> saveGoal({
    required int year,
    required int targetBooks,
    required int targetPages,
  }) async {
    final db = await _dbHelper.database;
    await db.insert(
      'reading_goals',
      {
        'year': year,
        'target_books': targetBooks,
        'target_pages': targetPages,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await loadStats();
  }
}