import 'package:material_ui/material_ui.dart';
import '../database/database_helper.dart';
import '../models/entry.dart';
import '../models/reading_session.dart';

class JournalProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  List<ReadingSession> _sessions = [];
  List<Entry> _entries = [];
  bool _isLoading = false;

  // Filtri per note, recensioni e citazioni
  String _entrySearchQuery = '';
  String? _selectedEntryType; // 'Nota', 'Recensione', 'Citazione'
  bool _onlyFavoriteEntries = false;

  bool get isLoading => _isLoading;
  List<ReadingSession> get sessions => List.unmodifiable(_sessions);
  List<Entry> get allEntries => List.unmodifiable(_entries);

  String get entrySearchQuery => _entrySearchQuery;
  String? get selectedEntryType => _selectedEntryType;
  bool get onlyFavoriteEntries => _onlyFavoriteEntries;

  /// Note/Recensioni/Citazioni filtrate per parola chiave, tipo e preferiti
  List<Entry> get filteredEntries {
    final query = _entrySearchQuery.trim().toLowerCase();

    return _entries.where((entry) {
      if (_selectedEntryType != null && entry.entryType != _selectedEntryType) {
        return false;
      }
      if (_onlyFavoriteEntries && !entry.isFavorite) {
        return false;
      }
      if (query.isNotEmpty) {
        final matchContent = entry.content.toLowerCase().contains(query);
        final matchTags = (entry.tags ?? '').toLowerCase().contains(query);
        final matchTitle = (entry.itemTitle ?? '').toLowerCase().contains(query);
        if (!matchContent && !matchTags && !matchTitle) return false;
      }
      return true;
    }).toList();
  }

  List<ReadingSession> sessionsForItem(int itemId) {
    return _sessions.where((s) => s.itemId == itemId).toList();
  }

  List<Entry> entriesForItem(int itemId) {
    return _entries.where((e) => e.itemId == itemId).toList();
  }

  // =========================================================
  // CARICAMENTO DATI
  // =========================================================

  Future<void> loadAll() async {
    _isLoading = true;
    notifyListeners();

    await Future.wait([
      loadSessions(notify: false),
      loadEntries(notify: false),
    ]);

    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadSessions({bool notify = true}) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('''
      SELECT s.*, i.title AS item_title
      FROM reading_sessions s
      INNER JOIN items i ON s.item_id = i.id
      ORDER BY s.date DESC, s.id DESC
    ''');

    _sessions = rows.map((row) => ReadingSession.fromMap(row)).toList();
    if (notify) notifyListeners();
  }

  Future<void> loadEntries({bool notify = true}) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('''
      SELECT e.*, i.title AS item_title
      FROM entries e
      INNER JOIN items i ON e.item_id = i.id
      ORDER BY e.date DESC, e.id DESC
    ''');

    _entries = rows.map((row) => Entry.fromMap(row)).toList();
    if (notify) notifyListeners();
  }

  // =========================================================
  // CRUD SESSIONI DI LETTURA
  // =========================================================

  /// Inserisce una sessione e, se [updateItemProgress] è true, aggiorna
  /// automaticamente current_page e status del contenuto associato.
  Future<int> addSession(
    ReadingSession session, {
    bool updateItemProgress = true,
  }) async {
    final db = await _dbHelper.database;
    final id = await db.insert(
      'reading_sessions',
      session.toMap()..remove('id'),
    );

    if (updateItemProgress && session.pagesRead > 0) {
      final itemRows = await db.query(
        'items',
        where: 'id = ?',
        whereArgs: [session.itemId],
        limit: 1,
      );

      if (itemRows.isNotEmpty) {
        final item = itemRows.first;
        final currentPage = (item['current_page'] as int?) ?? 0;
        final totalPages = (item['total_pages'] as int?) ?? 0;
        final newPage = currentPage + session.pagesRead;

        final updates = <String, dynamic>{
          'current_page': totalPages > 0 && newPage > totalPages
              ? totalPages
              : newPage,
        };

        if (totalPages > 0 && newPage >= totalPages) {
          updates['status'] = 'Letto';
          updates['completed_at'] = session.date;
        } else if (item['status'] == 'Da leggere') {
          updates['status'] = 'In lettura';
        }

        await db.update(
          'items',
          updates,
          where: 'id = ?',
          whereArgs: [session.itemId],
        );
      }
    }

    await loadSessions();
    return id;
  }

  Future<void> updateSession(ReadingSession session) async {
    if (session.id == null) return;
    final db = await _dbHelper.database;
    await db.update(
      'reading_sessions',
      session.toMap(),
      where: 'id = ?',
      whereArgs: [session.id],
    );
    await loadSessions();
  }

  Future<void> deleteSession(int id) async {
    final db = await _dbHelper.database;
    await db.delete('reading_sessions', where: 'id = ?', whereArgs: [id]);
    await loadSessions();
  }

  // =========================================================
  // CRUD NOTE, RECENSIONI E CITAZIONI
  // =========================================================

  Future<int> addEntry(Entry entry) async {
    final db = await _dbHelper.database;
    final id = await db.insert('entries', entry.toMap()..remove('id'));
    await loadEntries();
    return id;
  }

  Future<void> updateEntry(Entry entry) async {
    if (entry.id == null) return;
    final db = await _dbHelper.database;
    await db.update(
      'entries',
      entry.toMap(),
      where: 'id = ?',
      whereArgs: [entry.id],
    );
    await loadEntries();
  }

  Future<void> toggleFavoriteEntry(Entry entry) async {
    if (entry.id == null) return;
    final db = await _dbHelper.database;
    await db.update(
      'entries',
      {'is_favorite': entry.isFavorite ? 0 : 1},
      where: 'id = ?',
      whereArgs: [entry.id],
    );
    await loadEntries();
  }

  Future<void> deleteEntry(int id) async {
    final db = await _dbHelper.database;
    await db.delete('entries', where: 'id = ?', whereArgs: [id]);
    await loadEntries();
  }

  // =========================================================
  // FILTRI NOTE / CITAZIONI
  // =========================================================

  void setEntrySearchQuery(String query) {
    _entrySearchQuery = query;
    notifyListeners();
  }

  void setEntryTypeFilter(String? type) {
    _selectedEntryType = type;
    notifyListeners();
  }

  void setOnlyFavoriteEntries(bool value) {
    _onlyFavoriteEntries = value;
    notifyListeners();
  }

  void clearEntryFilters() {
    _entrySearchQuery = '';
    _selectedEntryType = null;
    _onlyFavoriteEntries = false;
    notifyListeners();
  }
}